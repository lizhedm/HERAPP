"""评估结果查询、入队、取消与进度（需求 3.4、6.2、6.3）。"""

from __future__ import annotations

from typing import Annotated

from fastapi import APIRouter, Query

from app.ai import public_failure_reason
from app.api.deps import RuntimeDep, check_range
from app.api.schemas import (
    CancelEvaluationsResponse,
    EnqueueOutcome,
    EnqueueRequest,
    EnqueueResponse,
    EnqueueResult,
    Evaluation,
    EvaluationList,
    EvaluationStatus,
    Progress,
)
from app.eval.queue import Candidate, plan, skip_reason
from app.eval.status import SUCCESS, effective_status
from app.store.db import EvaluationRecord

router = APIRouter(prefix="/v1/evaluations", tags=["evaluations"])

FromQuery = Annotated[str | None, Query(alias="from", description="起始日期（含）")]
ToQuery = Annotated[str | None, Query(alias="to", description="结束日期（含）")]


def _to_model(record: EvaluationRecord, status: str) -> Evaluation:
    return Evaluation(
        date=record.date,
        status=EvaluationStatus(status),
        overall_score=record.overall_score,
        emotion_type=record.emotion_type,
        emotion_score=record.emotion_score,
        intimacy_score=record.intimacy_score,
        summary=record.summary,
        highlights=record.highlights,
        fun_moments=record.fun_moments,
        observations=record.observations,
        prompt_version=record.prompt_version,
        file_hash=record.file_hash,
        eval_version=record.eval_version,
        evaluated_at=record.evaluated_at,
        fail_reason=public_failure_reason(record.fail_reason),
    )


@router.get("", response_model=EvaluationList, name="listEvaluations")
def list_evaluations(runtime: RuntimeDep, start: FromQuery = None, end: ToQuery = None) -> EvaluationList:
    """返回有评估记录或正在执行的日期，其余日期客户端按 PENDING 处理。"""
    check_range(start, end)
    runtime.days.refresh()
    out: list[Evaluation] = []
    for date, record, state in runtime.store.evaluation_snapshot(start, end):
        entry = runtime.days.get(date)
        status = effective_status(record, entry.file_hash if entry else None, state)
        if record is not None:
            out.append(_to_model(record, status))
        else:
            out.append(Evaluation(
                date=date, status=EvaluationStatus(status), overall_score=None,
                emotion_type=None, emotion_score=None, intimacy_score=None, summary=None,
                highlights=[], fun_moments=[], prompt_version=None, file_hash=None,
                observations={},
                eval_version=0, evaluated_at=None,
            ))
    return EvaluationList(evaluations=out)


@router.post("/enqueue", response_model=EnqueueResponse, name="enqueueEvaluations")
def enqueue(body: EnqueueRequest, runtime: RuntimeDep) -> EnqueueResponse:
    """同步完成后批量入队，或进入日详情时单日入队。

    单个日期且未强制时视为「进入 PENDING 日详情」，排到队首（需求 6.3）。批量入队按日期倒序，
    超出单次上限的日期返回 DEFERRED 并保持待评估。
    """
    runtime.days.refresh()
    today = runtime.today()
    requested = list(dict.fromkeys(body.dates))
    outcomes: dict[str, EnqueueOutcome] = {}
    eligible: list[str] = []
    for date in requested:
        entry = runtime.days.get(date)
        if entry is None:
            outcomes[date] = EnqueueOutcome.UNKNOWN_DATE
            continue
        record = runtime.store.evaluation(date)
        success_hash = record.file_hash if record is not None and record.status == SUCCESS else None
        candidate = Candidate(date, entry.message_count, entry.file_hash, success_hash)
        reason = skip_reason(candidate, today=today, force=body.force)
        if reason is not None:
            outcomes[date] = EnqueueOutcome(reason)
            continue
        eligible.append(date)

    queue_plan = plan(eligible, runtime.settings.max_dates_per_sync)
    before = runtime.store.queue_states(queue_plan.queued)
    front = len(requested) == 1 or body.force
    runtime.store.enqueue(queue_plan.queued, front=front, force=body.force)
    for date in queue_plan.queued:
        active = before.get(date) in ("queued", "running")
        outcomes[date] = EnqueueOutcome.ALREADY_QUEUED if active else EnqueueOutcome.QUEUED
    for date in queue_plan.deferred:
        outcomes[date] = EnqueueOutcome.DEFERRED

    states = runtime.store.queue_states(requested)
    results: list[EnqueueResult] = []
    for date in requested:
        entry = runtime.days.get(date)
        record = runtime.store.evaluation(date)
        status = effective_status(record, entry.file_hash if entry else None, states.get(date))
        results.append(EnqueueResult(date=date, status=EvaluationStatus(status), outcome=outcomes[date]))
    return EnqueueResponse(results=results)


@router.get("/progress", response_model=Progress, name="getEvaluationProgress")
def progress(runtime: RuntimeDep) -> Progress:
    p = runtime.store.progress()
    return Progress(queued=p.queued, running=p.running, done=p.done, failed=p.failed)


@router.post("/cancel", response_model=CancelEvaluationsResponse, name="cancelEvaluations")
def cancel(runtime: RuntimeDep) -> CancelEvaluationsResponse:
    """清除待执行的评估，已开始的评估继续至结束。"""
    return CancelEvaluationsResponse(cancelled=runtime.store.clear_queued())

"""持久化评估队列执行器。"""

from __future__ import annotations

import asyncio
import contextlib
import json
import logging
from collections.abc import Awaitable, Callable
from typing import TYPE_CHECKING

from app.ai import DeepSeekClient, DeepSeekOutputError, DeepSeekRequestError, parse_evaluation
from app.prompts import build_prompt
from app.store.db import EvaluationRecord

if TYPE_CHECKING:
    from app.runtime import Runtime

log = logging.getLogger(__name__)
EvaluateCall = Callable[[list[dict[str, str]]], Awaitable[str]]


class EvaluationExecutor:
    def __init__(
        self,
        runtime: Runtime,
        *,
        ai_call: EvaluateCall | None = None,
        concurrency: int | None = None,
        retries: int | None = None,
        client: DeepSeekClient | None = None,
    ) -> None:
        self.runtime = runtime
        configured = runtime.settings.ai_concurrency
        self.concurrency = (
            concurrency
            if concurrency is not None and 1 <= concurrency <= 5
            else configured
            if 1 <= configured <= 5
            else 3
        )
        self.retries = retries if retries is not None and retries >= 0 else runtime.settings.ai_retry_count
        self.client = client or DeepSeekClient(
            runtime.settings.ai_base_url,
            runtime.settings.ai_model,
            runtime.settings.ai_api_key,
            retry_count=self.retries,
        )
        self.ai_call = ai_call
        self._stop = asyncio.Event()

    async def evaluate_date(self, date: str) -> bool:
        entry = self.runtime.days.get(date)
        if entry is None or entry.message_count == 0 or date >= self.runtime.today():
            return False
        try:
            body = json.loads(entry.path.read_text(encoding="utf-8"))
            messages = body.get("messages", [])
            prompt = build_prompt(
                date,
                messages,
                body.get("participants", []),
                body.get("stats", {}),
                self.runtime.settings.prompt_version,
            )
            if self.ai_call is None:
                parsed = await self.client.complete_json(prompt)
            else:
                for attempt in range(self.retries + 1):
                    try:
                        parsed = parse_evaluation(await self.ai_call(prompt))
                        break
                    except Exception:
                        if attempt == self.retries:
                            raise
                        await asyncio.sleep(min(2**attempt, 11))
                else:
                    raise RuntimeError("AI 请求失败")
            self.runtime.store.save_evaluation(
                EvaluationRecord(
                    date=date,
                    status="SUCCESS",
                    overall_score=parsed.overall_score,
                    emotion_type=parsed.emotion_type,
                    emotion_score=parsed.emotion_score,
                    intimacy_score=parsed.intimacy_score,
                    summary=parsed.summary,
                    highlights=parsed.highlights,
                    fun_moments=parsed.fun_moments,
                    observations=parsed.observations,
                    prompt_version=self.runtime.settings.prompt_version,
                    file_hash=entry.file_hash,
                    eval_version=1,
                    evaluated_at=None,
                    fail_reason=None,
                )
            )
            return True
        except Exception as exc:
            reason = (
                str(exc) if isinstance(exc, DeepSeekRequestError | DeepSeekOutputError) else "评估处理失败"
            )
            self.runtime.store.save_evaluation(
                EvaluationRecord(
                    date=date,
                    status="FAILED",
                    overall_score=None,
                    emotion_type=None,
                    emotion_score=None,
                    intimacy_score=None,
                    summary=None,
                    highlights=[],
                    fun_moments=[],
                    observations={},
                    prompt_version=self.runtime.settings.prompt_version,
                    file_hash=entry.file_hash,
                    eval_version=1,
                    evaluated_at=None,
                    fail_reason=reason,
                )
            )
            log.warning("评估失败 date=%s reason=%s", date, reason)
            return False

    async def _worker(self) -> None:
        while not self._stop.is_set():
            claimed = self.runtime.store.claim_next()
            if claimed is None:
                return
            date, _ = claimed
            if self.runtime.days.get(date) is None:
                self.runtime.days.refresh()
            success = await self.evaluate_date(date)
            self.runtime.store.finish_queue(date, success=success)

    async def run_once(self) -> None:
        if not self.runtime.store.progress().queued:
            return
        self.runtime.days.refresh()
        async with asyncio.TaskGroup() as group:
            for _ in range(self.concurrency):
                group.create_task(self._worker())

    async def run(self) -> None:
        while not self._stop.is_set():
            await self.run_once()
            with contextlib.suppress(TimeoutError):
                await asyncio.wait_for(self._stop.wait(), timeout=0.5)

    def stop(self) -> None:
        self._stop.set()


# 简短别名供运维脚本和测试使用。
Executor = EvaluationExecutor

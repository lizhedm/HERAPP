"""本文件由 tests/generate.py 从 tests/registry/ 生成，测试函数与用例 ID 一一对应。

用例的 given / when / then 见各函数注释，断言在此实现。
实现一条用例时删除该条的 skip 标记。
"""

from pathlib import Path
from typing import Any

from conftest import AUTH, chat, make_settings, message, runtime_of, write_day
from fastapi.testclient import TestClient

from app.main import create_app
from app.store.db import EvaluationRecord, Store

DATE = "2026-10-20"


def _success(file_hash: str, prompt_version: str, score: int) -> EvaluationRecord:
    """模拟评估执行器写回的一条成功结果（本期执行器未接入）。"""
    return EvaluationRecord(
        date=DATE,
        status="SUCCESS",
        overall_score=score,
        emotion_type="SWEET",
        emotion_score=score,
        intimacy_score=score,
        summary="一起吃了早饭",
        highlights=["早安"],
        fun_moments=[],
        prompt_version=prompt_version,
        file_hash=file_hash,
        eval_version=0,
        evaluated_at=None,
        fail_reason=None,
    )


def _enqueue(client: TestClient, force: bool = False) -> dict[str, Any]:
    response = client.post("/v1/evaluations/enqueue", json={"dates": [DATE], "force": force}, headers=AUTH)
    assert response.status_code == 200
    result: dict[str, Any] = response.json()["results"][0]
    return result


def _listed(client: TestClient) -> dict[str, Any]:
    body = client.get("/v1/evaluations", params={"from": DATE, "to": DATE}, headers=AUTH).json()
    assert len(body["evaluations"]) == 1
    evaluation: dict[str, Any] = body["evaluations"][0]
    return evaluation


def _finish(store: Store, record: EvaluationRecord) -> EvaluationRecord:
    """执行器完成一次评估：写结果并把队列项移出待执行。"""
    saved = store.save_evaluation(record)
    store.clear_queued()
    return saved


def test_sys_backend_006(tmp_path: Path) -> None:
    """缓存键命中与失效"""
    # SYS-BACKEND-006 [P0] 评估缓存键由日期、文件哈希、提示词版本三者构成
    # 需求 REQ-16-35 / 章节 6.2
    # given: 同一日期在文件哈希或提示词版本变化前后各评估一次
    # when: 查询评估缓存
    # then: 三项全部相同时命中缓存，不重复调用 AI
    # then: 文件哈希变化时缓存失效并触发重评
    # then: 评估版本号首次为 1，每次重新评估加 1
    settings = make_settings(tmp_path)
    first_hash = write_day(settings.days_dir, DATE, chat())

    with TestClient(create_app(settings)) as client:
        store = runtime_of(client).store

        # 首次评估：入队 → 写回结果，evalVersion 为 1。
        assert _enqueue(client)["outcome"] == "QUEUED"
        saved = _finish(store, _success(first_hash, "v1", 70))
        assert saved.eval_version == 1
        listed = _listed(client)
        assert listed["status"] == "SUCCESS"
        assert listed["evalVersion"] == 1
        assert listed["fileHash"] == first_hash
        assert listed["promptVersion"] == "v1"

        # 日期、fileHash、promptVersion 全同：命中缓存，不入队，不调用 AI。
        cached = _enqueue(client)
        assert cached == {"date": DATE, "status": "SUCCESS", "outcome": "CACHED"}
        assert store.queue_states([DATE]) == {}

        # 日文件改写使 fileHash 变化：成功结果转为 STALE，再次入队触发重评。
        second_hash = write_day(settings.days_dir, DATE, [*chat(), message(9, "ta", content="晚安")])
        assert second_hash != first_hash
        assert _listed(client)["status"] == "STALE"
        requeued = _enqueue(client)
        assert requeued["outcome"] == "QUEUED"
        # 重评期间仍下发上次结果的状态，客户端照常展示上次结果。
        assert requeued["status"] == "STALE"
        resaved = _finish(store, _success(second_hash, "v1", 80))
        assert resaved.eval_version == 2
        assert _listed(client)["status"] == "SUCCESS"
        assert _enqueue(client)["outcome"] == "CACHED"

    # 提示词版本提升：历史日期保留原结果与原 promptVersion，状态仍为 SUCCESS，不自动重评
    # （需求 6.2「提示词版本策略」），手动「重新评估」时才用新版本重评。
    upgraded = make_settings(tmp_path, prompt_version="v2")
    with TestClient(create_app(upgraded)) as client:
        store = runtime_of(client).store
        listed = _listed(client)
        assert listed["status"] == "SUCCESS"
        assert listed["promptVersion"] == "v1"
        assert listed["evalVersion"] == 2
        assert _enqueue(client)["outcome"] == "CACHED"

        forced = _enqueue(client, force=True)
        assert forced["outcome"] == "QUEUED"
        assert store.queue_states([DATE]) == {DATE: "queued"}
        third = _finish(store, _success(second_hash, "v2", 85))
        assert third.eval_version == 3
        listed = _listed(client)
        assert listed["promptVersion"] == "v2"
        assert listed["evalVersion"] == 3
        assert listed["overallScore"] == 85

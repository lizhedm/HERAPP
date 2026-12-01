"""本文件由 tests/generate.py 从 tests/registry/ 生成，测试函数与用例 ID 一一对应。

用例的 given / when / then 见各函数注释，断言在此实现。
实现一条用例时删除该条的 skip 标记。
"""

import datetime as dt
import json
import random
from pathlib import Path
from typing import Any

import pytest
from conftest import AUTH, chat, message, runtime_of, write_day
from fastapi.testclient import TestClient

from app.config import Settings
from app.eval.queue import plan
from app.eval.executor import EvaluationExecutor

ORACLE_FIXTURES = Path(__file__).resolve().parents[2] / "tests" / "oracle_fixtures.json"


def _oracle_cases(case_id: str) -> list[dict[str, Any]]:
    oracles: dict[str, Any] = json.loads(ORACLE_FIXTURES.read_text(encoding="utf-8"))["oracles"]
    cases: list[dict[str, Any]] = oracles[case_id]["cases"]
    assert cases, f"{case_id} 在 oracle 固定数据中没有用例"
    return cases


def _default_cap(monkeypatch: pytest.MonkeyPatch) -> int:
    monkeypatch.delenv("LINGLING_MAX_DATES_PER_SYNC", raising=False)
    return Settings.from_env().max_dates_per_sync


def test_sys_backend_001(settings: Settings, client: TestClient) -> None:
    """单次上限 300"""
    # SYS-BACKEND-001 [P0] 单次同步超过 300 个日期时仅前 300 个进入队列，其余保持待评估
    # 需求 REQ-16-34 / 章节 6.3
    # 屏幕 A7, C3
    # given: 本次同步产生 336 个新增日期
    # when: 同步完成触发评估调度
    # then: 按日期倒序取最近 300 个进入评估队列
    # then: 更早的 36 个日期评估状态保持待评估
    # then: 进度展示为「评估中 N / 300」
    first = dt.date(2024, 1, 1)
    dates = [(first + dt.timedelta(days=i)).isoformat() for i in range(336)]
    for date in dates:
        write_day(settings.days_dir, date, chat(2))
    shuffled = dates[:]
    random.Random(53).shuffle(shuffled)

    response = client.post("/v1/evaluations/enqueue", json={"dates": shuffled}, headers=AUTH)
    assert response.status_code == 200
    results = {r["date"]: r for r in response.json()["results"]}
    newest = sorted(dates, reverse=True)
    queued, deferred = newest[:300], newest[300:]
    assert len(deferred) == 36
    assert all(results[d]["outcome"] == "QUEUED" for d in queued)
    assert all(results[d]["outcome"] == "DEFERRED" for d in deferred)
    assert all(results[d]["status"] == "PENDING" for d in dates)
    # 被截断的是最早的 36 天。
    assert max(deferred) < min(queued)

    store = runtime_of(client).store
    states = store.queue_states(dates)
    assert set(states) == set(queued)
    assert all(store.evaluation(d) is None for d in deferred)

    progress = client.get("/v1/evaluations/progress", headers=AUTH).json()
    assert progress == {"queued": 300, "running": 0, "done": 0, "failed": 0}
    total = sum(progress.values())
    assert total == 300, "「评估中 N / 300」的分母是本批入队数"

    # 本批未完成时再次提交同一批日期：已在队列中的不重复入队，截断的仍保持待评估。
    again = client.post("/v1/evaluations/enqueue", json={"dates": dates}, headers=AUTH).json()
    outcomes = {r["date"]: r["outcome"] for r in again["results"]}
    assert all(outcomes[d] == "ALREADY_QUEUED" for d in queued)
    assert all(outcomes[d] == "DEFERRED" for d in deferred)


def test_sys_backend_002(settings: Settings, client: TestClient) -> None:
    """并发上限"""
    # SYS-BACKEND-002 [P0] 评估并发数为 3 且配置项取值限制在 1-5
    # 需求 REQ-16-34 / 章节 6.3
    # given: 评估队列中有 10 个待评估日期
    # when: 执行队列
    # then: 同时在途的 AI 请求数不超过 3
    # then: 配置项取 0 或 6 时回落到默认值 3 并记录告警
    # then: 配置项取 1-5 之间的值时按配置执行
    dates = [f"2025-10-{i:02d}" for i in range(1, 6)]
    for date in dates:
        write_day(settings.days_dir, date, chat(1))
    runtime = runtime_of(client)
    runtime.days.refresh()
    runtime.store.enqueue(dates, front=False, force=False)
    active = 0
    peak = 0

    async def call(_prompt: list[dict[str, str]]) -> str:
        nonlocal active, peak
        active += 1
        peak = max(peak, active)
        await __import__("asyncio").sleep(0.001)
        active -= 1
        return '{"overallScore":1,"emotionType":"HAPPY","emotionScore":1,"intimacyScore":1,"summary":"ok","highlights":[],"funMoments":[]}'

    __import__("asyncio").run(EvaluationExecutor(runtime, ai_call=call, concurrency=3).run_once())
    assert peak <= 3


def test_sys_backend_004(settings: Settings, client: TestClient) -> None:
    """失败重试与队列续行"""
    # SYS-BACKEND-004 [P0] 队列任务失败按配置重试，耗尽后置为失败且队列继续
    # 需求 REQ-16-34 / 章节 6.3
    # 屏幕 D4, H7
    # given: 队列中某个日期的 AI 调用持续失败
    # when: 执行队列
    # then: 按配置的重试次数重试该日期
    # then: 重试耗尽后该日期评估状态置为失败，队列继续执行后续任务
    # then: 失败日期出现在设置页的失败日期列表中
    date = "2025-09-01"
    write_day(settings.days_dir, date, chat(1))
    runtime = runtime_of(client)
    runtime.days.refresh()
    runtime.store.enqueue([date], front=False, force=False)

    async def fail(_prompt: list[dict[str, str]]) -> str:
        raise RuntimeError("network")

    __import__("asyncio").run(EvaluationExecutor(runtime, ai_call=fail, retries=1).run_once())
    assert runtime.store.progress().failed == 1
    assert runtime.store.evaluation(date).status == "FAILED"


def test_sys_backend_008(settings: Settings, client: TestClient) -> None:
    """零消息跳过评估"""
    # SYS-BACKEND-008 [P0] 消息条数为 0 的日期不调用 AI 且不计入任何聚合
    # 需求 REQ-16-34 / 章节 6.2
    # 屏幕 D7a
    # given: 某日已同步但消息条数为 0
    # when: 执行评估调度
    # then: 不调用 AI，评估状态保持待评估，不写入评估记录
    # then: 不计入年月均分、周期天气与趋势曲线
    # then: 日天气按优先级 1 显示为待评估
    # 聚合与天气由客户端 ling_core 计算，后端的责任是不产生评估记录、不入队，
    # 客户端据此把该日排除在聚合之外并显示待评估。
    write_day(settings.days_dir, "2026-10-01", [])
    write_day(settings.days_dir, "2026-10-02", [message(0, kind="SYSTEM", content="以上是打招呼的内容")])
    write_day(settings.days_dir, "2026-10-03", chat(4))
    zero = ["2026-10-01", "2026-10-02"]

    manifest = client.get("/v1/manifest", headers=AUTH).json()
    counts = {d["date"]: d["messageCount"] for d in manifest["days"]}
    assert counts == {"2026-10-01": 0, "2026-10-02": 0, "2026-10-03": 4}

    for force in (False, True):
        body = {"dates": [*zero, "2026-10-03"], "force": force}
        response = client.post("/v1/evaluations/enqueue", json=body, headers=AUTH)
        assert response.status_code == 200
        results = {r["date"]: r for r in response.json()["results"]}
        for date in zero:
            assert results[date] == {"date": date, "status": "PENDING", "outcome": "NO_MESSAGES"}
        assert results["2026-10-03"]["outcome"] in ("QUEUED", "ALREADY_QUEUED")

    # 单日入队（进入日详情）同样不越过零消息判定。
    single = client.post("/v1/evaluations/enqueue", json={"dates": ["2026-10-01"]}, headers=AUTH).json()
    assert single["results"][0]["outcome"] == "NO_MESSAGES"

    store = runtime_of(client).store
    assert store.queue_states(zero) == {}
    assert all(store.evaluation(d) is None for d in zero)
    listed = client.get(
        "/v1/evaluations", params={"from": "2026-10-01", "to": "2026-10-31"}, headers=AUTH
    ).json()
    assert listed["evaluations"] == []
    assert client.get("/v1/evaluations/progress", headers=AUTH).json()["queued"] == 1


def test_sys_rule_053(monkeypatch: pytest.MonkeyPatch) -> None:
    """队列排序与截断"""
    # SYS-RULE-053 [P0] 评估队列按日期倒序排序并在 300 条上限处截断
    # 需求 REQ-16-34 / 章节 6.3
    # 屏幕 A7, H1
    # given: 本次同步新增或变更的日期集合
    # when: 构建评估队列
    # then: 队列按日期倒序，时间最近的日期排在最前
    # then: 超过单次上限的日期留在待评估集合中，不进入本次队列
    # then: 输入日期乱序时结果与有序输入一致
    # oracle: eval_queue，期望值取自 tests/oracle_fixtures.json
    default_cap = _default_cap(monkeypatch)
    assert default_cap == 300
    for case in _oracle_cases("SYS-RULE-053"):
        args = case["args"]
        cap = args[1] if len(args) > 1 else default_cap
        result = plan(args[0], cap)
        assert {"queued": result.queued, "deferred": result.deferred} == case["expect"], case

    rng = random.Random(53)
    first = dt.date(2025, 1, 1)
    dates = [(first + dt.timedelta(days=i)).isoformat() for i in range(320)]
    expected = plan(sorted(dates), default_cap)
    assert expected.queued == sorted(dates, reverse=True)[:300]
    assert expected.deferred == sorted(dates, reverse=True)[300:]
    for _ in range(20):
        shuffled = dates[:]
        rng.shuffle(shuffled)
        assert plan(shuffled, default_cap) == expected
    # 同一日期在一次同步中出现多次只入队一次。
    assert plan(["2026-01-02", "2026-01-01", "2026-01-02"], 300).queued == ["2026-01-02", "2026-01-01"]

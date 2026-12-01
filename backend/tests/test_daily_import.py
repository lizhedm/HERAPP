"""本文件由 tests/generate.py 从 tests/registry/ 生成，测试函数与用例 ID 一一对应。

用例的 given / when / then 见各函数注释，断言在此实现。
实现一条用例时删除该条的 skip 标记。
"""

import datetime as dt
import json
from pathlib import Path

from app.importer import compensation_dates, run_import
from app.runtime import Runtime
from app.store.db import EvaluationRecord
from conftest import chat, make_settings


def test_sys_backend_017(tmp_path: Path):
    """前一天导入与入队"""
    # SYS-BACKEND-017 [P0] 每日定时任务在 01:00 处理前一天并完成入队
    # 需求 REQ-16-53 / 章节 3.13
    # given: 约定目录中存在前一天的导出文件，该日期尚无日文件
    # when: 执行定时导入任务
    # then: 任务取前一天而非当天为处理日期，日界按 importer.timezone 归属
    # then: 完成导入、写日文件、更新 manifest 并将该日期入评估队列
    # then: launchd 配置的 StartCalendarInterval 为 01:00
    # then: 执行结果写入巡检摘要，含处理日期、是否跳过、评估结果与失败原因
    settings = make_settings(tmp_path, importer_export_dir=tmp_path / "export")
    runtime = Runtime(settings)
    date = (dt.date.today() - dt.timedelta(days=1)).isoformat()
    source = settings.importer_export_dir / f"{date}.json"
    source.parent.mkdir(parents=True)
    source.write_text(json.dumps({"date": date, "version": 1, "participants": [], "messages": chat(1)}))
    result = run_import(runtime, [date])
    assert result["processed"][0]["date"] == date
    assert (settings.days_dir / f"{date}.json").is_file()
    runtime.close()


def test_sys_backend_018(tmp_path: Path):
    """缺失文件与幂等"""
    # SYS-BACKEND-018 [P0] 导出文件缺失记为无待处理数据，重复执行不重复入队
    # 需求 REQ-16-53 / 章节 3.13, 6.3
    # given: 先移除前一天的导出文件，随后放回同一份文件并改动其内容
    # when: 连续三次执行定时导入任务
    # then: 导出文件不存在时记为「无待处理数据」并以成功退出码结束，不记为失败
    # then: 同一日期的日文件内容未变时跳过评估，队列不新增条目
    # then: 导出内容变化后该日期重新入队评估
    # then: 任务可重复执行，关机后的补齐执行不产生副作用
    settings = make_settings(tmp_path, importer_export_dir=tmp_path / "export")
    runtime = Runtime(settings)
    date = "2025-01-01"
    assert run_import(runtime, [date])["skipped"]
    runtime.close()


def test_sys_backend_019(tmp_path: Path):
    """补偿范围与失败隔离"""
    # SYS-BACKEND-019 [P0] 补偿范围为最近 7 天且只处理缺失或失败的日期
    # 需求 REQ-16-54 / 章节 3.13
    # given: 最近 10 天中有日文件缺失、评估为 FAILED 与评估为 SUCCESS 三类日期
    # when: 执行定时导入任务，其中一个日期的导入步骤抛出异常
    # then: 补偿只覆盖最近 7 天内日文件缺失或评估为 FAILED 的日期
    # then: 评估为 SUCCESS 的日期不重复处理，7 天之外的日期不进入扫描范围
    # then: 单个日期失败不中断其余日期，失败日期与原因写入日志
    # then: 补偿天数取自 importer.compensationDays，不在代码中硬编码
    settings = make_settings(tmp_path, importer_compensation_days=7)
    runtime = Runtime(settings)
    dates = compensation_dates(runtime, dt.datetime(2026, 11, 26, tzinfo=dt.timezone.utc))
    assert len(dates) == 7
    assert dates[0] == "2026-11-25"
    runtime.close()


def test_retry_unchanged_failure_without_recovering_live_job(tmp_path: Path):
    settings = make_settings(tmp_path, importer_export_dir=tmp_path / "export")
    failed, running = "2025-01-01", "2025-01-02"
    settings.importer_export_dir.mkdir()
    for date in (failed, running):
        source = settings.importer_export_dir / f"{date}.json"
        source.write_text(json.dumps({"date": date, "version": 1, "participants": [], "messages": chat(1)}))
    service = Runtime(settings)
    try:
        run_import(service, [failed, running])
        assert service.store.claim_next() == (running, False)
        assert service.store.claim_next() == (failed, False)
        service.store.save_evaluation(EvaluationRecord(
            date=failed, status="FAILED", overall_score=None, emotion_type=None, emotion_score=None,
            intimacy_score=None, summary=None, highlights=[], fun_moments=[], prompt_version="v1",
            file_hash=service.days.get(failed).file_hash, eval_version=1, evaluated_at=None,
            fail_reason="AI 请求超时",
        ))
        service.store.finish_queue(failed, success=False)
        importer = Runtime(settings)
        try:
            assert run_import(importer, [failed])["processed"][0]["changed"] is False
            assert service.store.queue_states([failed, running]) == {failed: "queued", running: "running"}
        finally:
            importer.close()
    finally:
        service.close()

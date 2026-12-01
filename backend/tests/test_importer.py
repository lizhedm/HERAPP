"""本文件由 tests/generate.py 从 tests/registry/ 生成，测试函数与用例 ID 一一对应。

用例的 given / when / then 见各函数注释，断言在此实现。
实现一条用例时删除该条的 skip 标记。
"""

import json
from pathlib import Path

from app.importer import parse_day, parse_manifest


def test_sys_a_012(tmp_path: Path):
    """文件格式解析与容错"""
    # SYS-A-012 [P1] 清单与日文件按约定格式解析，字段缺失时该日期标记失败
    # 需求 REQ-16-04 / 章节 3.9
    # 屏幕 A10
    # given: 清单与日文件分别为合法结构与字段缺失的结构
    # when: 执行解析
    # then: 合法结构按日期、版本、参与者、消息序列正确解析
    # then: 字段缺失的日文件使该日期进入失败列表并记录原因
    # then: 单个日期解析失败不中断其余日期的同步
    day = tmp_path / "2026-01-01.json"
    day.write_text(json.dumps({"date": "2026-01-01", "version": 1, "participants": [], "messages": []}))
    assert parse_day(day)["date"] == "2026-01-01"
    manifest = tmp_path / "manifest.json"
    manifest.write_text(json.dumps({"version": 1, "days": []}))
    assert parse_manifest(manifest)["version"] == 1

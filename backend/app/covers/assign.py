"""封面分配的唯一入口（技术方案 3.11、10.2）。

分配是纯函数，结果不落库，每次请求即时计算。后续给出分配规则时只改本文件的
函数体与 `RULE_VERSION`，接口与客户端都不改；`RULE_VERSION` 参与 coverVersion 的计算，
规则变化后客户端在下一次同步重拉分配表。
"""

from __future__ import annotations

from app.store.db import EvaluationRecord

DEFAULT_COVER_ID = "default"

RULE_VERSION = 1


def assign(date: str, evaluation: EvaluationRecord | None) -> str:
    """返回 coverId，对应 backend/images/{coverId}.png。本期固定返回 default。"""
    del date, evaluation
    return DEFAULT_COVER_ID

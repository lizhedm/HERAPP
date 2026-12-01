"""多端编辑的裁决规则（需求 3.8、技术方案 3.2）。

规则是最后写入者胜出，按客户端提交的 updatedAt 比较：较新者写入，较旧者判为 STALE
并附带远端记录。同一 updatedAt 重复提交同一内容视为重试，返回 ACCEPTED 而不改写，
使回写队列的重试幂等。同一 updatedAt 而内容不同属于两端时钟恰好相同的极端情形，
保留已写入的一份，后到者判为 STALE，结果确定且不会让两端互相覆盖。

本模块是纯函数，与 SQLite 无关，两种到达顺序下的结论可以直接穷举测试。
"""

from __future__ import annotations

from dataclasses import dataclass
from enum import StrEnum


class WriteBackEntity(StrEnum):
    # 与需求 14.27 的成员一一对应。
    DAY_CARD_USER_DATA = "DAY_CARD_USER_DATA"
    HIGHLIGHT_MEMORY = "HIGHLIGHT_MEMORY"
    PREFERENCE_ITEM = "PREFERENCE_ITEM"
    PREFERENCE_CATEGORY_CUSTOM = "PREFERENCE_CATEGORY_CUSTOM"
    GIFT_ITEM = "GIFT_ITEM"
    USER_PREFERENCE = "USER_PREFERENCE"
    ANNIVERSARY = "ANNIVERSARY"


class Verdict(StrEnum):
    ACCEPTED = "ACCEPTED"
    STALE = "STALE"


@dataclass(frozen=True)
class Stored:
    payload_json: str
    updated_at: int


def decide(stored: Stored | None, payload_json: str, updated_at: int) -> tuple[Verdict, bool]:
    """返回裁决结果与是否需要写入。payload_json 须为规范化序列化后的字符串。"""
    if stored is None or updated_at > stored.updated_at:
        return Verdict.ACCEPTED, True
    if updated_at == stored.updated_at and payload_json == stored.payload_json:
        return Verdict.ACCEPTED, False
    return Verdict.STALE, False

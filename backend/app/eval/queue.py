"""评估入队的纯函数部分：哪些日期该入队、按什么顺序、截断在哪里。

排序与截断对应需求 6.3 与 oracle `eval_queue`：按日期倒序，最近的日期先评估，
超过单次上限的日期留在待评估集合中。I/O 与 DeepSeek 调用不在本模块，
使这部分可以脱离数据库与网络做穷举测试。
"""

from __future__ import annotations

from collections.abc import Iterable
from dataclasses import dataclass


@dataclass(frozen=True)
class QueuePlan:
    queued: list[str]
    deferred: list[str]


def plan(dates: Iterable[str], cap: int) -> QueuePlan:
    """去重后按日期倒序，前 cap 个入队，其余保持待评估。"""
    ordered = sorted(set(dates), reverse=True)
    return QueuePlan(queued=ordered[:cap], deferred=ordered[cap:])


@dataclass(frozen=True)
class Candidate:
    date: str
    message_count: int
    file_hash: str
    # 已有 SUCCESS 记录时该记录的 fileHash，没有则为 None。
    success_file_hash: str | None


def skip_reason(candidate: Candidate, *, today: str, force: bool) -> str | None:
    """返回不入队的原因，应入队时返回 None。

    零消息日期与进行中日期不入队（需求 6.2、6.3），force 也不越过这两条。

    缓存键为「日期 + fileHash + promptVersion」。日期与 fileHash 相同的 SUCCESS 记录不重复评估：
    promptVersion 也相同时是缓存命中；promptVersion 不同时是提示词升级前的历史日期，
    按需求 6.2 的提示词版本策略保留原结果，只在手动「重新评估」（force）时用新版本重评。
    """
    if candidate.message_count == 0:
        return "NO_MESSAGES"
    if candidate.date >= today:
        return "IN_PROGRESS"
    if candidate.success_file_hash == candidate.file_hash and not force:
        return "CACHED"
    return None

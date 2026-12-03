# -*- coding: utf-8 -*-
"""评分需要的各维度统计数据。

实现需求文档 6.1 的互动统计与 6.4 的沟通比四分项。
两者使用同一份基础数据：排除系统消息后按时间升序的消息序列。

口径（需求 6.1）：
- 字数仅统计 TEXT 类型 content 中的中文汉字；拉丁字母、空白、标点、数字和表情不计入，其他类型字数计 0，条数照常计入。
- 系统消息不计入任何统计项，也不参与连续对话段判定。
- 相邻两条消息时间间隔超过 30 分钟视为新的对话段。
- 时区基准以写日文件所用的权威时区为准，首末消息时间按该时区呈现。
- 消息条数为 0 时 12 项全部为 None，由客户端渲染为「--」。

沟通比（需求 6.4）取值 0-100，由客户端 ling_core 纯函数计算并带 ruleVersion。
本模块在导出侧算出同一口径的值随日文件一同落盘，供后端评分与排错比对，
客户端仍以自身计算结果为展示依据，两处同源于本文件记录的基础数据。
"""

from __future__ import annotations

import datetime
import unicodedata
from decimal import Decimal, ROUND_HALF_UP
from typing import Dict, List, Optional, Sequence

from .msgtype import counts_chars, is_system

# 需求 6.1：相邻消息间隔超过 30 分钟视为新的对话段
SEGMENT_GAP_SECONDS = 30 * 60

# 需求 6.4：四分项权重
WEIGHT_EFFORT = 0.30
WEIGHT_INITIATION = 0.25
WEIGHT_RESPONSE = 0.25
WEIGHT_CONTINUATION = 0.20

# 需求 6.4：消息总条数少于 4 条时沟通比缺失
MIN_MESSAGES_FOR_BALANCE = 4

# 需求 6.4：沟通比低于 40 时日天气映射为「雾」，阈值在此留痕供后端排错
FOG_THRESHOLD = 40

# 沟通比口径版本。口径调整时加一，使历史日文件可区分由哪一版算出。
RULE_VERSION = 1

SIDES = ("me", "ta")


def char_count(message: Dict) -> int:
    """单条消息的字数：只计中文汉字，不计拉丁字母、空白、标点、数字和表情。"""
    if not counts_chars(message.get("type", "")):
        return 0
    content = message.get("content") or ""
    return sum(
        1
        for char in content
        if (
            "CJK UNIFIED IDEOGRAPH" in unicodedata.name(char, "")
            or "CJK COMPATIBILITY IDEOGRAPH" in unicodedata.name(char, "")
        )
    )


def parity(a: float, b: float) -> Optional[int]:
    """对等度 = 2 × min(甲, 乙) ÷ (甲 + 乙) × 100，四舍五入取整。

    两值相等得 100，一方为 0 得 0，两值同时为 0 按 100 计。
    公式关于双方对称，交换甲乙结果不变。
    """
    total = a + b
    if total == 0:
        return 100
    return _round_half_up(2 * min(a, b) / total * 100)


def _round_half_up(value: float) -> int:
    """四舍五入取整。

    Python 内置 round 为银行家舍入，0.5 向偶数靠，与需求的四舍五入不一致，
    因此用 Decimal 的 ROUND_HALF_UP 明确取半进。
    """
    return int(Decimal(str(value)).quantize(Decimal("1"), rounding=ROUND_HALF_UP))


def median(values: Sequence[float]) -> Optional[float]:
    """中位数。空序列返回 None。"""
    if not values:
        return None
    ordered = sorted(values)
    n = len(ordered)
    mid = n // 2
    if n % 2 == 1:
        return float(ordered[mid])
    return (ordered[mid - 1] + ordered[mid]) / 2


def active_messages(messages: Sequence[Dict]) -> List[Dict]:
    """排除系统消息并按时间升序，作为全部统计的基础数据。"""
    kept = [m for m in messages if not is_system(m.get("type", ""))]
    return sorted(kept, key=lambda m: (m.get("timestamp", 0), m.get("id", "")))


def split_segments(messages: Sequence[Dict]) -> List[List[Dict]]:
    """按 30 分钟间隔切分连续对话段。入参须为 active_messages 的结果。"""
    segments: List[List[Dict]] = []
    for message in messages:
        if not segments:
            segments.append([message])
            continue
        gap = (message["timestamp"] - segments[-1][-1]["timestamp"]) / 1000.0
        if gap > SEGMENT_GAP_SECONDS:
            segments.append([message])
        else:
            segments[-1].append(message)
    return segments


def reply_gaps(segments: Sequence[Sequence[Dict]]) -> Dict[str, List[float]]:
    """各方的段内回复间隔，单位秒，间隔归属回复方（需求 6.4）。

    只取连续对话段内发送方发生切换的相邻消息对，跨段的时间差不计为回复间隔。
    """
    gaps: Dict[str, List[float]] = {side: [] for side in SIDES}
    for segment in segments:
        for prev, curr in zip(segment, segment[1:]):
            if prev["senderId"] == curr["senderId"]:
                continue
            replier = curr["senderId"]
            if replier in gaps:
                gaps[replier].append((curr["timestamp"] - prev["timestamp"]) / 1000.0)
    return gaps


def continuation_rates(segments: Sequence[Sequence[Dict]]) -> Dict[str, Optional[float]]:
    """各方的被接话率 = 对方接话次数 ÷ 本方非段末消息数（需求 6.4）。

    非段末消息指该消息在所属段内存在后继消息。本方非段末消息数为 0 时该方返回 None。
    """
    non_final: Dict[str, int] = {side: 0 for side in SIDES}
    answered: Dict[str, int] = {side: 0 for side in SIDES}
    for segment in segments:
        for prev, curr in zip(segment, segment[1:]):
            sender = prev["senderId"]
            if sender not in non_final:
                continue
            non_final[sender] += 1
            if curr["senderId"] != sender:
                answered[sender] += 1
    return {
        side: (answered[side] / non_final[side] if non_final[side] else None)
        for side in SIDES
    }


def compute_interaction_stats(messages: Sequence[Dict], tz) -> Dict:
    """需求 6.1 的 12 项互动统计。

    消息条数为 0 时 12 项取 None，由客户端渲染为「--」。
    第 7、8、12 项分母为 0 时同样取 None。
    """
    active = active_messages(messages)
    total_count = len(active)

    per_count = {side: 0 for side in SIDES}
    per_chars = {side: 0 for side in SIDES}
    for message in active:
        sender = message["senderId"]
        if sender not in per_count:
            continue
        per_count[sender] += 1
        per_chars[sender] += char_count(message)
    total_chars = sum(per_chars.values())

    segments = split_segments(active)
    gaps = reply_gaps(segments)
    all_gaps = [g for side in SIDES for g in gaps[side]]

    def ratio(part: int, whole: int) -> Optional[float]:
        if whole == 0:
            return None
        return round(part / whole * 100, 1)

    def avg(total: int, count: int) -> Optional[float]:
        if count == 0:
            return None
        return round(total / count, 1)

    if total_count == 0:
        first_at = last_at = None
    else:
        first_at = _iso_local(active[0]["timestamp"], tz)
        last_at = _iso_local(active[-1]["timestamp"], tz)

    return {
        "messageCount": total_count or None,
        "charCount": total_chars if total_count else None,
        "countBySide": dict(per_count) if total_count else None,
        "countRatioBySide": (
            {side: ratio(per_count[side], total_count) for side in SIDES}
            if total_count else None
        ),
        "charsBySide": dict(per_chars) if total_count else None,
        "charRatioBySide": (
            {side: ratio(per_chars[side], total_chars) for side in SIDES}
            if total_count else None
        ),
        "avgCharsPerMessage": avg(total_chars, total_count),
        "avgCharsBySide": (
            {side: avg(per_chars[side], per_count[side]) for side in SIDES}
            if total_count else None
        ),
        "firstMessageAt": first_at,
        "lastMessageAt": last_at,
        "segmentCount": len(segments) if total_count else None,
        "longestSegmentLength": max((len(s) for s in segments), default=None) if total_count else None,
        "replyGapMedianSeconds": (
            round(median(all_gaps), 1) if all_gaps else None
        ),
    }


def _iso_local(timestamp_ms: int, tz) -> str:
    """UTC epoch 毫秒按权威时区换算为带偏移的 ISO 时刻。

    首末消息时间按权威时区呈现，设备时区变化不改变结果（需求 6.1）。
    """
    moment = datetime.datetime.fromtimestamp(timestamp_ms / 1000.0, tz=datetime.timezone.utc)
    return moment.astimezone(tz).isoformat(timespec="seconds")


def compute_balance(messages: Sequence[Dict]) -> Dict:
    """需求 6.4 的沟通比与四分项。

    消息总条数少于 4 条时沟通比缺失，balance 取 None。
    分项不可用时从合成中剔除，沟通比按剩余分项的权重归一化后合成。
    """
    active = active_messages(messages)
    total_count = len(active)

    per_count = {side: 0 for side in SIDES}
    per_chars = {side: 0 for side in SIDES}
    for message in active:
        sender = message["senderId"]
        if sender not in per_count:
            continue
        per_count[sender] += 1
        per_chars[sender] += char_count(message)

    segments = split_segments(active)

    # 投入对等：条数对等度与字数对等度取较低者，恒可用
    effort = min(
        parity(per_count["me"], per_count["ta"]),
        parity(per_chars["me"], per_chars["ta"]),
    )

    # 发起对等：段的首条消息发送方即该段发起方，可用条件为段数 ≥ 2
    initiations = {side: 0 for side in SIDES}
    for segment in segments:
        starter = segment[0]["senderId"]
        if starter in initiations:
            initiations[starter] += 1
    initiation = (
        parity(initiations["me"], initiations["ta"]) if len(segments) >= 2 else None
    )

    # 响应对等：回复间隔中位数的对等度，可用条件为双方各至少有 1 个段内回复间隔
    gaps = reply_gaps(segments)
    medians = {side: median(gaps[side]) for side in SIDES}
    if medians["me"] is not None and medians["ta"] is not None:
        # 间隔越短越积极，对等度衡量双方节奏的接近程度，公式对称故直接取两个中位数
        response = parity(medians["me"], medians["ta"])
    else:
        response = None

    # 接续对等：被接话率的对等度，可用条件为双方各至少有 1 条非段末消息
    rates = continuation_rates(segments)
    if rates["me"] is not None and rates["ta"] is not None:
        continuation = parity(rates["me"], rates["ta"])
    else:
        continuation = None

    items = [
        ("effortBalance", effort, WEIGHT_EFFORT),
        ("initiationBalance", initiation, WEIGHT_INITIATION),
        ("responseBalance", response, WEIGHT_RESPONSE),
        ("continuationBalance", continuation, WEIGHT_CONTINUATION),
    ]

    if total_count < MIN_MESSAGES_FOR_BALANCE:
        balance = None
    else:
        available = [(value, weight) for _, value, weight in items if value is not None]
        weight_sum = sum(weight for _, weight in available)
        balance = (
            _round_half_up(sum(value * weight for value, weight in available) / weight_sum)
            if weight_sum > 0 else None
        )

    result = {name: value for name, value, _ in items}
    result.update({
        "balance": balance,
        "msgCount": total_count,
        "ruleVersion": RULE_VERSION,
        "isFog": balance is not None and balance < FOG_THRESHOLD,
    })
    return result

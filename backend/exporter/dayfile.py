# -*- coding: utf-8 -*-
"""日文件的切分、构造与落盘。

技术方案 3.6 的导入流程：解析聊天导出 → 按权威时区归入日期 → 写 days/{date}.json
→ 计算 fileHash（messages 数组规范化序列化后的 SHA-256）→ 更新 manifest 的 version
与该日 etag → 对变更日期入队评估。

日期归属以权威时区为准，写入配置项 importer.timezone，默认 Asia/Shanghai。
设备时区变化不参与任何日期归属（技术方案 3.5）。

fileHash 只对 messages 内容取值，不含 syncedAt 等易变字段，
确保重新导入相同内容不触发重评（技术方案 3.6）。
"""

from __future__ import annotations

import datetime
import hashlib
import json
import os
from typing import Dict, Iterable, List, Optional, Sequence

from .stats import compute_balance, compute_interaction_stats

# 日文件结构版本。结构调整时加一。
DAY_FILE_VERSION = 1


def local_date(timestamp_ms: int, tz) -> str:
    """UTC epoch 毫秒按权威时区归属到 YYYY-MM-DD。

    权威时区的 23:59 与次日 00:01 分属两个日期，与设备时区无关。
    """
    moment = datetime.datetime.fromtimestamp(timestamp_ms / 1000.0, tz=datetime.timezone.utc)
    return moment.astimezone(tz).strftime("%Y-%m-%d")


def bucket_by_date(messages: Iterable[Dict], tz) -> Dict[str, List[Dict]]:
    """按权威时区把消息归入日期桶。"""
    buckets: Dict[str, List[Dict]] = {}
    for message in messages:
        date = local_date(message["timestamp"], tz)
        buckets.setdefault(date, []).append(message)
    for date in buckets:
        buckets[date].sort(key=lambda m: (m["timestamp"], m.get("id", "")))
    return buckets


def normalize_messages(messages: Sequence[Dict]) -> List[Dict]:
    """把消息规范化为日文件的 messages 元素。

    字段顺序与键集合固定，使同一批消息无论来源与处理顺序都序列化为同一字符串，
    fileHash 因此只随内容变化。
    """
    normalized = []
    for message in sorted(messages, key=lambda m: (m["timestamp"], m.get("id", ""))):
        item = {
            "id": message["id"],
            "senderId": message["senderId"],
            "timestamp": _iso_utc(message["timestamp"]),
            "type": message["type"],
            "content": message.get("content") or "",
        }
        # 原始类型号只在映射为 OTHER 时保留，供事后补映射，不参与任何统计
        if message.get("rawType") is not None:
            item["rawType"] = message["rawType"]
        normalized.append(item)
    return normalized


def _iso_utc(timestamp_ms: int) -> str:
    """UTC epoch 毫秒转 ISO-8601 Z 形式，与需求 3.9 的日文件示例一致。"""
    moment = datetime.datetime.fromtimestamp(timestamp_ms / 1000.0, tz=datetime.timezone.utc)
    return moment.strftime("%Y-%m-%dT%H:%M:%SZ")


def compute_file_hash(normalized: Sequence[Dict]) -> str:
    """messages 数组规范化序列化后的 SHA-256。

    只对 messages 取值，不含 syncedAt、stats 等派生或易变字段，
    使重新导入相同聊天内容得到相同哈希，不触发重评。
    """
    payload = json.dumps(normalized, ensure_ascii=False, sort_keys=True, separators=(",", ":"))
    return hashlib.sha256(payload.encode("utf-8")).hexdigest()


def build_day_file(date: str, messages: Sequence[Dict], participants: Sequence[Dict], tz) -> Dict:
    """构造一天的日文件内容。

    除需求 3.9 规定的 date、version、participants、messages、fileHash、syncedAt 之外，
    另附 stats 与 balance：评分需要的各维度统计数据随原始记录一同落盘，
    使后端评分与排错无需重算，客户端仍以 ling_core 的纯函数结果为展示依据。
    """
    normalized = normalize_messages(messages)
    return {
        "date": date,
        "version": DAY_FILE_VERSION,
        "participants": list(participants),
        "messages": normalized,
        "fileHash": compute_file_hash(normalized),
        "syncedAt": datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "timezone": str(getattr(tz, "key", tz)),
        "stats": compute_interaction_stats(messages, tz),
        "balance": compute_balance(messages),
        "typeBreakdown": type_breakdown(messages),
    }


def type_breakdown(messages: Sequence[Dict]) -> Dict[str, int]:
    """各消息类型的条数，含系统消息，供核对导出是否覆盖全部类型。"""
    counts: Dict[str, int] = {}
    for message in messages:
        key = message.get("type", "OTHER")
        counts[key] = counts.get(key, 0) + 1
    return dict(sorted(counts.items()))


def read_existing_hash(path: str) -> Optional[str]:
    """读取已有日文件的 fileHash，用于判断内容是否变化。"""
    if not os.path.exists(path):
        return None
    try:
        with open(path, encoding="utf-8") as handle:
            return json.load(handle).get("fileHash")
    except (OSError, json.JSONDecodeError, ValueError):
        return None


def write_day_file(out_dir: str, day_file: Dict) -> Dict:
    """落盘一天的日文件，返回写入结果。

    内容未变时保留原文件不动：syncedAt 每次执行都会变，
    若无条件覆盖会让文件 mtime 失去「内容何时变化」的含义。
    先比对 fileHash 再决定是否写入，使重复执行无副作用（技术方案 3.7 的幂等性）。
    """
    os.makedirs(out_dir, exist_ok=True)
    path = os.path.join(out_dir, f"{day_file['date']}.json")
    previous = read_existing_hash(path)
    changed = previous != day_file["fileHash"]

    if changed:
        tmp = f"{path}.tmp"
        with open(tmp, "w", encoding="utf-8") as handle:
            json.dump(day_file, handle, ensure_ascii=False, indent=1)
            handle.write("\n")
        os.replace(tmp, path)

    return {
        "date": day_file["date"],
        "path": path,
        "changed": changed,
        "fileHash": day_file["fileHash"],
        "previousHash": previous,
        "messageCount": len(day_file["messages"]),
    }

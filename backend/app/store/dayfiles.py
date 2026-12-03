"""日文件目录的只读索引。

日文件由导出管线写入目录（技术方案 3.6、3.7），后端只读。索引按文件的
`(mtime_ns, size)` 判定变化，未变的文件不重新解析，因此每次请求前调用
`refresh()` 的代价是一次目录遍历，导出管线新写入的日期无需重启即可下发。

文件内容不合格（日期与文件名不符、缺 messages、fileHash 形态不对）时该文件
不进入清单，原因记入 `invalid` 供 `/v1/health` 报告。客户端因此只会拿到可解析的
日文件，不合格的日期在客户端表现为未同步，与需求 3.6 的失败日期口径一致。
"""

from __future__ import annotations

import datetime as dt
import json
import re
import threading
from dataclasses import dataclass
from pathlib import Path
from typing import Any

DATE_RE = re.compile(r"^\d{4}-\d{2}-\d{2}$")
HASH_RE = re.compile(r"^[0-9a-f]{64}$")

# 系统消息不计入消息条数（需求 6.1），只含系统消息的日期按零消息处理。
NON_COUNTED_TYPES = frozenset({"SYSTEM"})


@dataclass(frozen=True)
class DayEntry:
    date: str
    path: Path
    file_hash: str
    message_count: int
    updated_at: str
    stamp: tuple[int, int]
    interaction: dict[str, int]


def is_valid_date(value: str) -> bool:
    if not DATE_RE.match(value):
        return False
    try:
        dt.date.fromisoformat(value)
    except ValueError:
        return False
    return True


def _iso_utc(epoch_seconds: float) -> str:
    moment = dt.datetime.fromtimestamp(epoch_seconds, tz=dt.UTC)
    return moment.strftime("%Y-%m-%dT%H:%M:%SZ")


def parse_day_file(path: Path, stamp: tuple[int, int], mtime: float) -> DayEntry:
    """解析单个日文件为索引条目。不合格时抛 ValueError，消息即报告给健康检查的原因。"""
    date = path.stem
    if not is_valid_date(date):
        raise ValueError("文件名不是 YYYY-MM-DD 日期")
    try:
        body: Any = json.loads(path.read_bytes())
    except (OSError, ValueError) as exc:
        raise ValueError(f"无法解析为 JSON: {exc}") from exc
    if not isinstance(body, dict):
        raise ValueError("顶层不是对象")
    if body.get("date") != date:
        raise ValueError("date 字段与文件名不一致")
    messages = body.get("messages")
    if not isinstance(messages, list):
        raise ValueError("缺少 messages 数组")
    file_hash = body.get("fileHash")
    if not isinstance(file_hash, str) or not HASH_RE.match(file_hash):
        raise ValueError("fileHash 不是 64 位小写十六进制")
    count = sum(1 for m in messages if isinstance(m, dict) and m.get("type") not in NON_COUNTED_TYPES)
    raw_stats = body.get("stats")
    stats = raw_stats if isinstance(raw_stats, dict) else {}
    raw_counts = stats.get("countBySide")
    counts = raw_counts if isinstance(raw_counts, dict) else {}
    raw_chars = stats.get("charsBySide")
    chars = raw_chars if isinstance(raw_chars, dict) else {}
    values = {
        "messageCount": stats.get("messageCount", count),
        "charCount": stats.get("charCount"),
        "meCount": counts.get("me"),
        "taCount": counts.get("ta"),
        "meChars": chars.get("me"),
        "taChars": chars.get("ta"),
        "segmentCount": stats.get("segmentCount"),
        "longestSegmentLength": stats.get("longestSegmentLength"),
        "replyGapMedianSeconds": (
            round(stats["replyGapMedianSeconds"])
            if isinstance(stats.get("replyGapMedianSeconds"), (int, float))
            else None
        ),
    }
    synced_at = body.get("syncedAt")
    updated_at = synced_at if isinstance(synced_at, str) and synced_at else _iso_utc(mtime)
    return DayEntry(
        date=date,
        path=path,
        file_hash=file_hash,
        message_count=count,
        updated_at=updated_at,
        stamp=stamp,
        interaction={
            key: value
            for key, value in values.items()
            if isinstance(value, int) and not isinstance(value, bool)
        },
    )


class DayIndex:
    def __init__(self, directory: Path) -> None:
        self.directory = directory
        self._entries: dict[str, DayEntry] = {}
        self._invalid: dict[str, str] = {}
        self._invalid_stamps: dict[str, tuple[int, int]] = {}
        self._lock = threading.Lock()

    def refresh(self) -> None:
        with self._lock:
            seen: set[str] = set()
            if self.directory.is_dir():
                for path in sorted(self.directory.glob("*.json")):
                    try:
                        stat = path.stat()
                    except OSError:
                        continue
                    name = path.name
                    seen.add(name)
                    stamp = (stat.st_mtime_ns, stat.st_size)
                    current = self._entries.get(path.stem)
                    if current is not None and current.stamp == stamp:
                        continue
                    if self._invalid_stamps.get(name) == stamp:
                        continue
                    try:
                        entry = parse_day_file(path, stamp, stat.st_mtime)
                    except ValueError as exc:
                        self._entries.pop(path.stem, None)
                        self._invalid[name] = str(exc)
                        self._invalid_stamps[name] = stamp
                        continue
                    self._invalid.pop(name, None)
                    self._invalid_stamps.pop(name, None)
                    self._entries[entry.date] = entry
            for date in [d for d, e in self._entries.items() if e.path.name not in seen]:
                del self._entries[date]
            for name in [n for n in self._invalid if n not in seen]:
                del self._invalid[name]
                self._invalid_stamps.pop(name, None)

    def entries(self, start: str | None = None, end: str | None = None) -> list[DayEntry]:
        """按日期升序返回区间内的条目，区间两端均含。"""
        with self._lock:
            items = sorted(self._entries.values(), key=lambda e: e.date)
        return [e for e in items if (start is None or e.date >= start) and (end is None or e.date <= end)]

    def get(self, date: str) -> DayEntry | None:
        with self._lock:
            return self._entries.get(date)

    @property
    def invalid(self) -> dict[str, str]:
        with self._lock:
            return dict(self._invalid)

    def last_updated_at(self) -> str | None:
        with self._lock:
            stamps = [e.stamp[0] for e in self._entries.values()]
        return _iso_utc(max(stamps) / 1e9) if stamps else None

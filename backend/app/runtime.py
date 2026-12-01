"""进程内单例：设置、SQLite、日文件索引、封面库，以及每日巡检。

巡检在服务进程内按日执行，而不是由独立进程执行：封面派生结果与 coverVersion
保存在服务进程的内存中，独立进程派生的新文件要等服务重启才会被下发。
"""

from __future__ import annotations

import asyncio
import contextlib
import datetime as dt
import logging
import secrets
import shutil
from dataclasses import dataclass
from zoneinfo import ZoneInfo

from app.ai import DeepSeekClient
from app.config import Settings
from app.covers.derive import CoverLibrary
from app.eval.executor import EvaluationExecutor
from app.gate import upsert
from app.store.dayfiles import DayIndex
from app.store.db import Store

log = logging.getLogger(__name__)

# 巡检时刻取权威时区 04:00：晚于 01:00 的定时导入与 03:00 的备份（技术方案 3.7、3.8）。
INSPECT_HOUR = 4


@dataclass(frozen=True)
class InspectionReport:
    cover_version: str
    cover_problems: dict[str, str]
    day_count: int
    invalid_day_files: dict[str, str]
    queue_depth: int
    disk_free_bytes: int


class Runtime:
    def __init__(self, settings: Settings) -> None:
        self.settings = settings
        self.tz = ZoneInfo(settings.timezone)
        self.store = Store(settings.db_path)
        if self.store.gate_credential("gate") is None:
            upsert(self.store, "gate", settings.gate_password)
        if self.store.gate_credential("gate_ta") is None:
            upsert(self.store, "gate_ta", settings.gate_ta_password)
        if self.store.gate_credential("content") is None:
            upsert(self.store, "content", settings.content_gate_password)
        self.days = DayIndex(settings.days_dir)
        self.gate_sessions: dict[str, str] = {}
        self.covers = CoverLibrary(settings.cover_dir, settings.cover_cache_dir)
        self.evaluator_status = "NOT_CONFIGURED"
        self.executor: EvaluationExecutor | None = None

    def start(self) -> None:
        """启动时派生全部封面并建立日文件索引，完成后才开始接受请求。"""
        self.covers.sync()
        self.days.refresh()
        self.store.recover_running()
        if self.settings.ai_base_url and self.settings.ai_api_key:
            client = DeepSeekClient(
                self.settings.ai_base_url, self.settings.ai_model, self.settings.ai_api_key,
                retry_count=self.settings.ai_retry_count,
            )
            try:
                self.evaluator_status = (
                    "READY" if asyncio.run(client.model_available()) else "MODEL_UNAVAILABLE"
                )
            except Exception:
                self.evaluator_status = "MODEL_UNAVAILABLE"
            if self.evaluator_status == "READY":
                self.executor = EvaluationExecutor(self, client=client)

    def close(self) -> None:
        self.gate_sessions.clear()
        self.store.close()

    def new_gate_session(self, perspective: str) -> str:
        token = secrets.token_urlsafe(32)
        self.gate_sessions[token] = perspective
        return token

    def today(self) -> str:
        return dt.datetime.now(self.tz).date().isoformat()

    def disk_free_bytes(self) -> int:
        target = self.settings.data_dir
        target.mkdir(parents=True, exist_ok=True)
        return shutil.disk_usage(target).free

    def inspect(self) -> InspectionReport:
        """每日巡检：重新派生变化的封面原图、删除旧派生文件、刷新日文件索引，写一行摘要。"""
        covers = self.covers.sync()
        self.days.refresh()
        cutoff = int(
            (
                dt.datetime.now(dt.UTC) - dt.timedelta(days=self.settings.image_unreferenced_retention_days)
            ).timestamp()
            * 1000
        )
        for _, content_hash in self.store.purge_images(cutoff):
            root = self.settings.data_dir / "images" / content_hash[:2] / content_hash[2:4]
            for path in (root / content_hash, root / f"{content_hash}_thumb"):
                with contextlib.suppress(FileNotFoundError):
                    path.unlink()
        progress = self.store.progress()
        report = InspectionReport(
            cover_version=covers.cover_version,
            cover_problems=dict(covers.problems),
            day_count=len(self.days.entries()),
            invalid_day_files=self.days.invalid,
            queue_depth=progress.queued + progress.running,
            disk_free_bytes=self.disk_free_bytes(),
        )
        log.info(
            "巡检 coverVersion=%s 封面异常=%d 日文件=%d 不合格日文件=%d 队列深度=%d 磁盘余量=%.1fGB",
            report.cover_version,
            len(report.cover_problems),
            report.day_count,
            len(report.invalid_day_files),
            report.queue_depth,
            report.disk_free_bytes / 1024**3,
        )
        return report

    def seconds_until_next_inspection(self, now: dt.datetime | None = None) -> float:
        current = now or dt.datetime.now(self.tz)
        target = current.replace(hour=INSPECT_HOUR, minute=0, second=0, microsecond=0)
        if target <= current:
            target += dt.timedelta(days=1)
        return (target - current).total_seconds()

"""导出文件导入与校验。"""

from __future__ import annotations

import contextlib
import datetime as dt
import hashlib
import json
import logging
import tempfile
from pathlib import Path
from typing import Any
from zoneinfo import ZoneInfo

log = logging.getLogger(__name__)


def parse_manifest(path: Path) -> dict[str, Any]:
    value = json.loads(path.read_text(encoding="utf-8"))
    if not isinstance(value, dict) or not isinstance(value.get("days"), list):
        raise ValueError("manifest 缺少 days")
    return value


def parse_day(path: Path) -> dict[str, Any]:
    value = json.loads(path.read_text(encoding="utf-8"))
    if not isinstance(value, dict):
        raise ValueError("日文件顶层不是对象")
    for field in ("date", "version", "participants", "messages"):
        if field not in value:
            raise ValueError(f"日文件缺少 {field}")
    if not isinstance(value["date"], str) or not isinstance(value["messages"], list):
        raise ValueError("日文件字段类型错误")
    return value


def normalized_hash(messages: list[dict[str, Any]]) -> str:
    material = json.dumps(messages, ensure_ascii=False, sort_keys=True, separators=(",", ":"))
    return hashlib.sha256(material.encode("utf-8")).hexdigest()


def import_day(runtime: Any, source: Path, date: str | None = None) -> dict[str, Any]:
    body = parse_day(source)
    target_date = date or str(body["date"])
    if target_date != body["date"]:
        raise ValueError("日期与文件名不一致")
    messages = body["messages"]
    payload = dict(body)
    payload["date"] = target_date
    payload["fileHash"] = normalized_hash(messages)
    payload.setdefault("timezone", runtime.settings.timezone)
    payload.setdefault("version", 1)
    payload.setdefault("participants", [])
    payload.setdefault("syncedAt", dt.datetime.now(dt.UTC).strftime("%Y-%m-%dT%H:%M:%SZ"))
    path = runtime.settings.days_dir / f"{target_date}.json"
    old_hash = None
    if path.exists():
        with contextlib.suppress(OSError, ValueError):
            old_hash = json.loads(path.read_text(encoding="utf-8")).get("fileHash")
    changed = old_hash != payload["fileHash"]
    if changed:
        path.parent.mkdir(parents=True, exist_ok=True)
        with tempfile.NamedTemporaryFile(
            mode="w", encoding="utf-8", dir=path.parent, delete=False
        ) as staged:
            staged_path = Path(staged.name)
            try:
                staged.write(json.dumps(payload, ensure_ascii=False, indent=1) + "\n")
                staged.close()
                staged_path.replace(path)
            finally:
                staged_path.unlink(missing_ok=True)
    runtime.days.refresh()
    entry = runtime.days.get(target_date)
    current = runtime.store.evaluation(target_date)
    needs_evaluation = (
        current is None or current.status == "FAILED" or current.file_hash != payload["fileHash"]
    )
    if entry is not None and entry.message_count > 0 and target_date < runtime.today() and needs_evaluation:
        runtime.store.enqueue([target_date], front=False, force=False)
    return {
        "date": target_date,
        "changed": changed,
        "fileHash": payload["fileHash"],
        "messageCount": len(messages),
    }


def compensation_dates(runtime: Any, now: dt.datetime | None = None) -> list[str]:
    current = now or dt.datetime.now(ZoneInfo(runtime.settings.timezone))
    end = current.date() - dt.timedelta(days=1)
    days = runtime.settings.importer_compensation_days
    # compensationDays 是任务总回看窗口，窗口末端就是前一天。
    return [(end - dt.timedelta(days=i)).isoformat() for i in range(days)]


def run_import(runtime: Any, dates: list[str] | None = None) -> dict[str, Any]:
    target_dates = compensation_dates(runtime) if dates is None else dates
    summary: dict[str, Any] = {"dates": target_dates, "processed": [], "skipped": [], "failures": []}
    export_dir = runtime.settings.importer_export_dir
    for date in target_dates:
        source = export_dir / f"{date}.json"
        try:
            if not source.exists():
                summary["skipped"].append({"date": date, "reason": "无待处理数据"})
                continue
            current = runtime.store.evaluation(date)
            source_body = parse_day(source)
            source_hash = normalized_hash(source_body["messages"])
            day_exists = (runtime.settings.days_dir / f"{date}.json").is_file()
            success = current is not None and current.status == "SUCCESS" and current.file_hash == source_hash
            if day_exists and success:
                summary["skipped"].append({"date": date, "reason": "SUCCESS"})
                continue
            if dates is None and date != target_dates[0] and day_exists and not (
                current is not None and (current.status == "FAILED" or current.fail_reason)
            ):
                summary["skipped"].append({"date": date, "reason": "无补偿任务"})
                continue
            summary["processed"].append(import_day(runtime, source, date))
        except Exception as exc:
            summary["failures"].append({"date": date, "error": f"{type(exc).__name__}: {exc}"})
            log.exception("导入失败 date=%s", date)
    return summary

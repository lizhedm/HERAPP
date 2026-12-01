# -*- coding: utf-8 -*-
"""导出编排：取数、按日切分、写日文件、记录摘要。

一次执行覆盖一个日期区间，每天一个日文件写入 chatfiles 目录。
同一区间重复执行结果相同：内容未变的日期不重写文件、不记为变更（技术方案 3.7 的幂等性）。

区间内某个目标取数失败不中断其余目标与其余日期，失败原因写入摘要，
使单次执行的部分失败可定位而不丢失已成功的部分。
"""

from __future__ import annotations

import datetime
import json
import os
import traceback
from typing import Dict, List, Optional, Sequence

from zoneinfo import ZoneInfo

from . import wechat_source
from .dayfile import bucket_by_date, build_day_file, write_day_file

# 需求 3.9：日文件的 participants
PARTICIPANTS = [
    {"id": wechat_source.SELF_ID, "name": "我"},
    {"id": wechat_source.PEER_ID, "name": "TA"},
]


def load_config(path: str) -> Dict:
    """读取导出配置。缺键取默认值，使配置文件只写需要改的项。"""
    with open(path, encoding="utf-8") as handle:
        config = json.load(handle)

    targets = [
        t for t in config.get("targets", [])
        if isinstance(t, str) and t.strip() and "这里填入" not in t
    ]
    return {
        "targets": targets,
        "timezone": config.get("timezone", "Asia/Shanghai"),
        "outputDir": config.get("outputDir", "chatfiles"),
        "lookbackDays": int(config.get("lookbackDays", 40)),
    }


def date_range(end_date: datetime.date, days: int) -> List[str]:
    """以 end_date 为最后一天、长度为 days 的日期列表，升序。"""
    return [
        (end_date - datetime.timedelta(days=offset)).strftime("%Y-%m-%d")
        for offset in range(days - 1, -1, -1)
    ]


def previous_date(tz) -> str:
    """权威时区下的前一天。定时任务的处理日期（技术方案 3.7）。"""
    today = datetime.datetime.now(tz).date()
    return (today - datetime.timedelta(days=1)).strftime("%Y-%m-%d")


def export_range(
    config: Dict,
    dates: Sequence[str],
    out_dir: str,
    verbose: bool = True,
) -> Dict:
    """导出给定日期列表，每天一个日文件。

    取数按整个区间一次性拉取而非逐日调用：导出工具的每次启动都要解密数据库，
    逐日调用会把这项固定开销乘以天数。
    """
    tz = ZoneInfo(config["timezone"])
    summary = {
        "startedAt": datetime.datetime.now(tz).isoformat(timespec="seconds"),
        "timezone": config["timezone"],
        "dates": list(dates),
        "outputDir": out_dir,
        "targets": config["targets"],
        "written": [],
        "unchanged": [],
        "empty": [],
        "failures": [],
        "messageTotal": 0,
    }

    if not config["targets"]:
        summary["failures"].append({"scope": "config", "error": "配置中没有有效的导出目标"})
        return summary

    # 区间端点按权威时区换算为 UTC 秒，使日期归属不随本机时区变化
    first = datetime.datetime.strptime(dates[0], "%Y-%m-%d").replace(tzinfo=tz)
    last = datetime.datetime.strptime(dates[-1], "%Y-%m-%d").replace(tzinfo=tz)
    start = int(first.timestamp())
    end = int((last + datetime.timedelta(days=1)).timestamp()) - 1

    # 各目标的消息汇总到同一组日期桶：日文件按日期组织，一天内与多个目标的
    # 对话属于同一天的记录，participants 的 ta 代表对侧整体。
    merged: Dict[str, List[Dict]] = {}
    for target in config["targets"]:
        try:
            messages = wechat_source.fetch_messages(target, start, end)
        except wechat_source.SourceUnavailable as exc:
            summary["failures"].append({"scope": "source", "target": target, "error": str(exc)})
            return summary
        except Exception as exc:  # 单个目标失败不影响其余目标
            summary["failures"].append({
                "scope": "target",
                "target": target,
                "error": f"{type(exc).__name__}: {exc}",
            })
            if verbose:
                print(f"  取数失败 {target}：{exc}")
            continue

        if verbose:
            print(f"  取数 {target}：{len(messages)} 条")
        summary["messageTotal"] += len(messages)
        for date, bucket in bucket_by_date(messages, tz).items():
            merged.setdefault(date, []).extend(bucket)

    wanted = set(dates)
    for date in dates:
        bucket = merged.get(date, [])
        if not bucket:
            summary["empty"].append(date)
            if verbose:
                print(f"  {date} 无消息")
            continue
        try:
            day_file = build_day_file(date, bucket, PARTICIPANTS, tz)
            result = write_day_file(out_dir, day_file)
        except Exception as exc:  # 单个日期失败不中断其余日期
            summary["failures"].append({
                "scope": "date",
                "date": date,
                "error": f"{type(exc).__name__}: {exc}",
                "trace": traceback.format_exc(limit=3),
            })
            if verbose:
                print(f"  写入失败 {date}：{exc}")
            continue

        entry = {
            "date": date,
            "messageCount": result["messageCount"],
            "fileHash": result["fileHash"],
            "balance": day_file["balance"]["balance"],
        }
        if result["changed"]:
            summary["written"].append(entry)
        else:
            summary["unchanged"].append(entry)
        if verbose:
            state = "写入" if result["changed"] else "未变"
            balance = entry["balance"] if entry["balance"] is not None else "--"
            print(f"  {date} {state} {result['messageCount']} 条，沟通比 {balance}")

    # 区间外的日期桶说明取数返回了超出请求范围的消息，记入摘要便于发现区间参数问题
    extra = sorted(set(merged) - wanted)
    if extra:
        summary["outOfRange"] = extra

    summary["finishedAt"] = datetime.datetime.now(tz).isoformat(timespec="seconds")
    return summary


def append_log(log_path: str, summary: Dict) -> None:
    """向巡检日志追加一行执行摘要。

    技术方案 3.12 要求定时导入每次执行写一行摘要，含处理日期、是否跳过、失败原因，
    使「前一天的卡片为什么没有结果」可在一处定位。
    """
    os.makedirs(os.path.dirname(log_path), exist_ok=True)
    line = {
        "at": summary.get("finishedAt") or summary.get("startedAt"),
        "dates": f"{summary['dates'][0]}..{summary['dates'][-1]}" if summary["dates"] else "",
        "written": [e["date"] for e in summary["written"]],
        "unchanged": [e["date"] for e in summary["unchanged"]],
        "empty": summary["empty"],
        "messageTotal": summary["messageTotal"],
        "failures": summary["failures"],
    }
    with open(log_path, "a", encoding="utf-8") as handle:
        handle.write(json.dumps(line, ensure_ascii=False) + "\n")

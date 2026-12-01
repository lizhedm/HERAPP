#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""把本机微信聊天记录导出为本项目的日文件格式。

每天一个文件写入 backend/chatfiles/{YYYY-MM-DD}.json，内容为需求 3.9 的日文件结构
（date、version、participants、messages、fileHash、syncedAt），另附评分需要的
各维度统计数据：需求 6.1 的 12 项互动统计与 6.4 的沟通比四分项。

用法：

    # 导出最近 40 天（默认区间，取自配置的 lookbackDays）
    python3 export_wechat_daily.py --backfill

    # 导出前一天，供每日 01:00 的定时任务调用
    python3 export_wechat_daily.py --yesterday

    # 导出指定区间或单日
    python3 export_wechat_daily.py --from 2026-10-01 --to 2026-10-31
    python3 export_wechat_daily.py --date 2026-11-24

    # 导出数据库中全部历史日期
    python3 export_wechat_daily.py --all

    # 只检查取数环境是否就绪
    python3 export_wechat_daily.py --check

日期归属以配置的 timezone 为权威（默认 Asia/Shanghai），设备时区变化不改变归属。
同一区间重复执行不产生副作用：内容未变的日期保留原文件。
"""

from __future__ import annotations

import argparse
import datetime
import json
import os
import sys

from zoneinfo import ZoneInfo

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)

from exporter import wechat_source
from exporter.run import (
    append_log, date_range, export_range, load_config, previous_date,
)

CONFIG_FILE = os.path.join(HERE, "profiles", "wechat_export_targets.json")
LOG_FILE = os.path.join(HERE, "logs", "export.log")


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(
        description="导出微信聊天记录为本项目日文件格式",
        formatter_class=argparse.RawDescriptionHelpFormatter,
    )
    scope = parser.add_mutually_exclusive_group()
    scope.add_argument("--backfill", action="store_true",
                       help="导出最近 N 天，N 取配置的 lookbackDays（默认 40）")
    scope.add_argument("--yesterday", action="store_true",
                       help="只导出前一天，供每日 01:00 的定时任务调用")
    scope.add_argument("--all", action="store_true",
                       help="导出数据库中全部历史日期（从 2000-01-01 到今天）")
    scope.add_argument("--date", metavar="YYYY-MM-DD", help="只导出指定日期")
    scope.add_argument("--check", action="store_true", help="只检查取数环境，不导出")

    parser.add_argument("--from", dest="date_from", metavar="YYYY-MM-DD", help="区间起始日期")
    parser.add_argument("--to", dest="date_to", metavar="YYYY-MM-DD", help="区间结束日期")
    parser.add_argument("--days", type=int, help="覆盖配置的 lookbackDays")
    parser.add_argument("--config", default=CONFIG_FILE, help="配置文件路径")
    parser.add_argument("--out", help="输出目录，默认取配置的 outputDir")
    parser.add_argument("--quiet", action="store_true", help="只输出摘要")
    return parser.parse_args()


def resolve_dates(args: argparse.Namespace, config: dict, tz) -> list:
    """按命令行参数确定要处理的日期列表。"""
    if args.yesterday:
        return [previous_date(tz)]
    if args.all:
        today = datetime.datetime.now(tz).date()
        return date_range(today, (today - datetime.date(2000, 1, 1)).days + 1)
    if args.date:
        _validate_date(args.date)
        return [args.date]
    if args.date_from or args.date_to:
        today = datetime.datetime.now(tz).date()
        start = _parse_date(args.date_from) if args.date_from else today
        end = _parse_date(args.date_to) if args.date_to else today
        if start > end:
            raise SystemExit(f"起始日期 {start} 晚于结束日期 {end}")
        span = (end - start).days + 1
        return date_range(end, span)

    # 默认与 --backfill 同义：最近 N 天，含当天
    days = config["lookbackDays"] if args.days is None else args.days
    if days < 1:
        raise SystemExit(f"天数须不小于 1，当前为 {days}")
    return date_range(datetime.datetime.now(tz).date(), days)


def _parse_date(text: str) -> datetime.date:
    _validate_date(text)
    return datetime.datetime.strptime(text, "%Y-%m-%d").date()


def _validate_date(text: str) -> None:
    try:
        datetime.datetime.strptime(text, "%Y-%m-%d")
    except ValueError:
        raise SystemExit(f"日期格式须为 YYYY-MM-DD，当前为 {text}")


def print_check(diagnosis: dict) -> int:
    """输出取数环境诊断。全部就绪返回 0，否则返回 1 并给出处置步骤。"""
    print("取数环境检查：")
    print(f"  导出工具        {diagnosis['cliPath'] or '未安装'}")
    print(f"  微信数据目录    {'存在' if diagnosis['dataDirExists'] else '不存在'}"
          f"  {diagnosis['dataDir']}")
    print(f"  数据目录可读    {'是' if diagnosis['dataDirReadable'] else '否'}")
    if diagnosis["dataDirError"]:
        print(f"                  {diagnosis['dataDirError']}")
    print(f"  密钥已提取      {'是' if diagnosis['keysExtracted'] else '否'}"
          f"  {diagnosis['keysFile']}")
    print(f"  数据库已解密    {'是' if diagnosis['decryptedReady'] else '否'}"
          f"  {diagnosis['decryptedIndex']}")
    print(f"  zstd 解压后端   {diagnosis['zstdDecoder'] or '无'}")

    blockers = []
    if not diagnosis["cliInstalled"]:
        blockers.append(
            f"安装导出工具：npm install -g @canghe_ai/{wechat_source.CLI_NAME}，"
            f"随后执行 sudo {wechat_source.CLI_NAME} init 提取数据库密钥"
        )
    if diagnosis["dataDirExists"] and not diagnosis["dataDirReadable"]:
        # 磁盘访问权限按发起进程所属的应用授予，宿主应用不是终端时加错对象仍然读不到数据
        blockers.append(
            f"授予磁盘访问权限：系统设置 → 隐私与安全性 → 完全磁盘访问权限，"
            f"加入 {diagnosis['hostApp']}，然后退出该程序重新打开"
        )
    if not diagnosis["dataDirExists"]:
        blockers.append("未找到微信数据目录，确认本机已登录微信并产生过聊天记录")
    if diagnosis["cliInstalled"] and not diagnosis["keysExtracted"]:
        blockers.append(f"提取数据库密钥：sudo {wechat_source.CLI_NAME} init")
    if diagnosis["zstdDecoder"] is None:
        blockers.append(
            "安装 zstd 解压后端，消息正文可能为 zstd 压缩："
            "pip3 install zstandard，或 brew install zstd"
        )

    if blockers:
        print("\n待处理项：")
        for index, item in enumerate(blockers, 1):
            print(f"  {index}. {item}")
        return 1
    print("\n取数环境就绪。")
    return 0


def main() -> int:
    args = parse_args()

    diagnosis = wechat_source.probe()
    if args.check:
        return print_check(diagnosis)

    if not os.path.exists(args.config):
        print(f"配置文件不存在：{args.config}")
        return 1
    try:
        config = load_config(args.config)
    except (json.JSONDecodeError, ValueError) as exc:
        print(f"配置文件格式错误：{exc}")
        return 1

    if not config["targets"]:
        print(f"配置中没有有效的导出目标，请在 {args.config} 的 targets 中填入微信会话名称")
        return 1

    tz = ZoneInfo(config["timezone"])
    dates = resolve_dates(args, config, tz)
    out_dir = args.out or os.path.join(HERE, config["outputDir"])

    verbose = not args.quiet
    if verbose:
        print(f"目标 {'、'.join(config['targets'])}")
        print(f"区间 {dates[0]} 至 {dates[-1]}（{len(dates)} 天，时区 {config['timezone']}）")
        print(f"输出 {out_dir}")

    summary = export_range(config, dates, out_dir, verbose=verbose)
    append_log(LOG_FILE, summary)

    print(
        f"\n完成：写入 {len(summary['written'])} 天，"
        f"未变 {len(summary['unchanged'])} 天，"
        f"无消息 {len(summary['empty'])} 天，"
        f"失败 {len(summary['failures'])} 项，"
        f"消息 {summary['messageTotal']} 条"
    )

    if summary["failures"]:
        print("\n失败项：")
        for failure in summary["failures"]:
            scope = failure.get("target") or failure.get("date") or failure["scope"]
            print(f"  [{failure['scope']}] {scope}：{failure['error']}")
        # 取数工具不可用时直接给出处置步骤，避免用户再去翻日志
        if any(f["scope"] == "source" for f in summary["failures"]):
            print()
            print_check(diagnosis)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())

# -*- coding: utf-8 -*-
"""微信导出管线的单测。

覆盖需求 6.1 的 12 项互动统计、6.4 的沟通比四分项、技术方案 3.6 的日界切分与
fileHash 口径，以及取数适配层的字段名容错。

只依赖标准库，用 unittest 编写，使本机无 pytest 时也可执行：

    cd backend && python3 -m unittest discover -s tests -p 'test_exporter*.py' -v
"""

from __future__ import annotations

import datetime
import hashlib
import json
import os
import shutil
import sqlite3
import subprocess
import sys
import tempfile
import unittest
import unittest.mock
from zoneinfo import ZoneInfo

BACKEND = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
if BACKEND not in sys.path:
    sys.path.insert(0, BACKEND)

from exporter import msgtype
from exporter.dayfile import (
    bucket_by_date, build_day_file, compute_file_hash, local_date,
    normalize_messages, write_day_file,
)
from exporter.stats import (
    char_count, compute_balance, compute_interaction_stats, continuation_rates, parity,
    reply_gaps, split_segments, active_messages,
)
from exporter import wechat_source
from exporter.wechat_source import (
    _content_to_text, _strip_group_prefix, fetch_messages, normalize_record,
)

TZ = ZoneInfo("Asia/Shanghai")
PARTICIPANTS = [{"id": "me", "name": "我"}, {"id": "ta", "name": "TA"}]


def at(hour, minute, day=24, month=11, year=2026):
    """权威时区的某个时刻，返回 UTC epoch 毫秒。"""
    return int(datetime.datetime(year, month, day, hour, minute, tzinfo=TZ).timestamp() * 1000)


def msg(identifier, sender, timestamp, content="", kind=msgtype.TEXT):
    return {"id": identifier, "senderId": sender, "timestamp": timestamp,
            "type": kind, "content": content}


class TestMessageType(unittest.TestCase):
    """需求 14.18 的 13 个成员与微信原始类型的映射。"""

    def test_covers_thirteen_members(self):
        self.assertEqual(len(msgtype.ALL_TYPES), 13)
        self.assertEqual(set(msgtype.ALL_TYPES), set(msgtype.CN_LABEL))

    def test_maps_known_types(self):
        expected = {
            (1, 0): msgtype.TEXT, (3, 0): msgtype.IMAGE, (34, 0): msgtype.VOICE,
            (43, 0): msgtype.VIDEO, (47, 0): msgtype.STICKER, (48, 0): msgtype.LOCATION,
            (50, 0): msgtype.CALL, (10000, 0): msgtype.SYSTEM,
            (49, 6): msgtype.FILE, (49, 33): msgtype.LINK,
            (49, 2000): msgtype.TRANSFER, (49, 2001): msgtype.RED_PACKET,
        }
        for (raw, sub), want in expected.items():
            self.assertEqual(msgtype.map_type(raw, sub), want, f"{raw}/{sub}")

    def test_unknown_falls_back_to_other(self):
        self.assertEqual(msgtype.map_type(8888, 0), msgtype.OTHER)
        self.assertEqual(msgtype.map_type(None, None), msgtype.OTHER)
        self.assertEqual(msgtype.map_type("not-a-number"), msgtype.OTHER)

    def test_only_text_counts_chars(self):
        self.assertTrue(msgtype.counts_chars(msgtype.TEXT))
        for kind in msgtype.ALL_TYPES:
            if kind != msgtype.TEXT:
                self.assertFalse(msgtype.counts_chars(kind), kind)


class TestParity(unittest.TestCase):
    """需求 6.4 的对等度公式：2 × min ÷ (甲+乙) × 100，四舍五入取整。"""

    def test_equal_sides_score_full(self):
        self.assertEqual(parity(5, 5), 100)
        self.assertEqual(parity(1, 1), 100)

    def test_one_side_zero_scores_zero(self):
        self.assertEqual(parity(5, 0), 0)
        self.assertEqual(parity(0, 5), 0)

    def test_both_zero_scores_full(self):
        self.assertEqual(parity(0, 0), 100)

    def test_is_symmetric(self):
        for a, b in [(3, 1), (7, 2), (10, 9), (100, 1)]:
            self.assertEqual(parity(a, b), parity(b, a), f"{a},{b}")

    def test_rounds_half_up(self):
        # 2 × 1 ÷ 3 × 100 = 66.67 → 67
        self.assertEqual(parity(2, 1), 67)
        # 2 × 1 ÷ 4 × 100 = 50
        self.assertEqual(parity(3, 1), 50)


class TestSegments(unittest.TestCase):
    """需求 6.1：相邻消息间隔超过 30 分钟视为新的对话段。"""

    def test_exactly_thirty_minutes_stays_in_segment(self):
        messages = [msg("a", "me", at(9, 0), "x"), msg("b", "ta", at(9, 30), "y")]
        self.assertEqual(len(split_segments(active_messages(messages))), 1)

    def test_beyond_thirty_minutes_starts_new_segment(self):
        messages = [msg("a", "me", at(9, 0), "x"), msg("b", "ta", at(9, 31), "y")]
        self.assertEqual(len(split_segments(active_messages(messages))), 2)

    def test_system_messages_do_not_bridge_segments(self):
        # 系统消息不参与对话段判定，移除后首末两条相距 60 分钟应为两段
        messages = [
            msg("a", "me", at(9, 0), "x"),
            msg("s", "me", at(9, 30), "撤回", msgtype.SYSTEM),
            msg("b", "ta", at(10, 0), "y"),
        ]
        self.assertEqual(len(split_segments(active_messages(messages))), 2)

    def test_reply_gaps_belong_to_replier_and_skip_cross_segment(self):
        messages = [
            msg("a", "me", at(9, 0), "x"),
            msg("b", "ta", at(9, 5), "y"),      # ta 回复，间隔 300 秒
            msg("c", "me", at(10, 0), "z"),     # 跨段，不计为回复间隔
            msg("d", "ta", at(10, 2), "w"),     # ta 回复，间隔 120 秒
        ]
        gaps = reply_gaps(split_segments(active_messages(messages)))
        self.assertEqual(gaps["ta"], [300.0, 120.0])
        self.assertEqual(gaps["me"], [])

    def test_continuation_rate_uses_non_final_messages(self):
        messages = [
            msg("a", "me", at(9, 0), "x"),      # 非段末，被 ta 接话
            msg("b", "ta", at(9, 5), "y"),      # 非段末，被 me 接话
            msg("c", "me", at(9, 8), "z"),      # 段末，不计入
        ]
        rates = continuation_rates(split_segments(active_messages(messages)))
        self.assertEqual(rates["me"], 1.0)
        self.assertEqual(rates["ta"], 1.0)


class TestInteractionStats(unittest.TestCase):
    """需求 6.1 的 12 项互动统计。"""

    def test_zero_messages_yield_all_none(self):
        stats = compute_interaction_stats([], TZ)
        self.assertTrue(all(value is None for value in stats.values()), stats)

    def test_counts_and_chars(self):
        messages = [
            msg("a", "me", at(9, 0), "早安"),          # 2 字
            msg("b", "ta", at(9, 1), "早"),            # 1 字
            msg("c", "me", at(9, 2), "", msgtype.IMAGE),  # 计条数不计字数
        ]
        stats = compute_interaction_stats(messages, TZ)
        self.assertEqual(stats["messageCount"], 3)
        self.assertEqual(stats["charCount"], 3)
        self.assertEqual(stats["countBySide"], {"me": 2, "ta": 1})
        self.assertEqual(stats["charsBySide"], {"me": 2, "ta": 1})

    def test_char_count_only_counts_chinese_and_english_letters(self):
        self.assertEqual(char_count(msg("a", "me", at(9, 0), "你好 ABC 123!?")), 5)
        self.assertEqual(char_count(msg("b", "me", at(9, 0), "é café")), 5)

    def test_trims_whitespace_in_char_count(self):
        stats = compute_interaction_stats([msg("a", "me", at(9, 0), "  早安  ")], TZ)
        self.assertEqual(stats["charCount"], 2)

    def test_system_messages_excluded_from_every_item(self):
        messages = [
            msg("a", "me", at(9, 0), "早安"),
            msg("s", "ta", at(9, 1), "你撤回了一条消息", msgtype.SYSTEM),
        ]
        stats = compute_interaction_stats(messages, TZ)
        self.assertEqual(stats["messageCount"], 1)
        self.assertEqual(stats["countBySide"], {"me": 1, "ta": 0})
        self.assertEqual(stats["charCount"], 2)

    def test_first_and_last_use_authoritative_timezone(self):
        messages = [msg("a", "me", at(9, 0), "x"), msg("b", "ta", at(21, 30), "y")]
        stats = compute_interaction_stats(messages, TZ)
        self.assertTrue(stats["firstMessageAt"].startswith("2026-11-24T09:00:00+08:00"))
        self.assertTrue(stats["lastMessageAt"].startswith("2026-11-24T21:30:00+08:00"))

    def test_ratios_and_averages_guard_zero_denominator(self):
        # 全为非文本消息时总字数为 0，字数占比的分母为 0
        messages = [
            msg("a", "me", at(9, 0), "", msgtype.IMAGE),
            msg("b", "ta", at(9, 1), "", msgtype.STICKER),
        ]
        stats = compute_interaction_stats(messages, TZ)
        self.assertIsNone(stats["charRatioBySide"]["me"])
        self.assertEqual(stats["avgCharsPerMessage"], 0.0)

    def test_segment_and_median_items(self):
        messages = [
            msg("a", "me", at(9, 0), "x"),
            msg("b", "ta", at(9, 5), "y"),
            msg("c", "me", at(10, 0), "z"),
        ]
        stats = compute_interaction_stats(messages, TZ)
        self.assertEqual(stats["segmentCount"], 2)
        self.assertEqual(stats["longestSegmentLength"], 2)
        self.assertEqual(stats["replyGapMedianSeconds"], 300.0)

    def test_median_without_any_reply_is_none(self):
        messages = [msg("a", "me", at(9, 0), "x"), msg("b", "me", at(9, 5), "y")]
        self.assertIsNone(compute_interaction_stats(messages, TZ)["replyGapMedianSeconds"])


class TestBalance(unittest.TestCase):
    """需求 6.4 的沟通比与四分项可用条件。"""

    def test_below_minimum_sample_has_no_balance(self):
        messages = [msg(str(i), "me" if i % 2 else "ta", at(9, i), "x") for i in range(3)]
        result = compute_balance(messages)
        self.assertIsNone(result["balance"])
        self.assertEqual(result["msgCount"], 3)

    def test_four_messages_reach_minimum_sample(self):
        messages = [msg(str(i), "me" if i % 2 else "ta", at(9, i), "ab") for i in range(4)]
        self.assertIsNotNone(compute_balance(messages)["balance"])

    def test_initiation_needs_two_segments(self):
        single = [msg(str(i), "me" if i % 2 else "ta", at(9, i), "ab") for i in range(4)]
        self.assertIsNone(compute_balance(single)["initiationBalance"])

        two = single + [msg("x", "ta", at(11, 0), "ab"), msg("y", "me", at(11, 5), "ab")]
        self.assertIsNotNone(compute_balance(two)["initiationBalance"])

    def test_response_needs_a_gap_on_both_sides(self):
        one_sided = [msg(str(i), "me", at(9, i * 2), "ab") for i in range(4)]
        one_sided.append(msg("r", "ta", at(9, 20), "ab"))
        self.assertIsNone(compute_balance(one_sided)["responseBalance"])

    def test_perfect_alternation_scores_full(self):
        messages = [msg(str(i), "me" if i % 2 else "ta", at(9, i * 5), "ab") for i in range(8)]
        messages += [msg(f"s{i}", "ta" if i % 2 else "me", at(11, i * 5), "ab") for i in range(8)]
        result = compute_balance(messages)
        self.assertEqual(result["effortBalance"], 100)
        self.assertEqual(result["balance"], 100)
        self.assertFalse(result["isFog"])

    def test_one_sided_conversation_scores_low_and_flags_fog(self):
        messages = [msg(str(i), "me", at(9, i), "x" * 20) for i in range(12)]
        messages.append(msg("r", "ta", at(9, 30), "嗯"))
        result = compute_balance(messages)
        self.assertLess(result["balance"], 40)
        self.assertTrue(result["isFog"])

    def test_effort_takes_lower_of_count_and_char_parity(self):
        # 条数对等（各 2 条）而字数悬殊，投入对等应取字数侧的较低值
        messages = [
            msg("a", "me", at(9, 0), "x" * 100),
            msg("b", "ta", at(9, 1), "嗯"),
            msg("c", "me", at(9, 2), "x" * 100),
            msg("d", "ta", at(9, 3), "嗯"),
        ]
        result = compute_balance(messages)
        self.assertEqual(result["effortBalance"], parity(202, 2))

    def test_records_rule_version(self):
        self.assertEqual(compute_balance([])["ruleVersion"], 1)


class TestDayFile(unittest.TestCase):
    """技术方案 3.6 的日界切分与 fileHash 口径。"""

    def test_day_boundary_follows_authoritative_timezone(self):
        late = at(23, 59, day=24)
        early = at(0, 1, day=25)
        self.assertEqual(local_date(late, TZ), "2026-11-24")
        self.assertEqual(local_date(early, TZ), "2026-11-25")

    def test_bucketing_splits_across_midnight(self):
        messages = [msg("a", "me", at(23, 59, day=24), "睡了"),
                    msg("b", "ta", at(0, 1, day=25), "晚安")]
        buckets = bucket_by_date(messages, TZ)
        self.assertEqual(sorted(buckets), ["2026-11-24", "2026-11-25"])
        self.assertEqual([len(v) for _, v in sorted(buckets.items())], [1, 1])

    def test_file_hash_ignores_input_order(self):
        a = msg("m1", "me", at(9, 0), "a")
        b = msg("m2", "ta", at(9, 5), "b")
        self.assertEqual(
            compute_file_hash(normalize_messages([a, b])),
            compute_file_hash(normalize_messages([b, a])),
        )

    def test_file_hash_changes_with_content(self):
        base = [msg("m1", "me", at(9, 0), "a")]
        changed = [msg("m1", "me", at(9, 0), "b")]
        self.assertNotEqual(
            compute_file_hash(normalize_messages(base)),
            compute_file_hash(normalize_messages(changed)),
        )

    def test_file_hash_excludes_synced_at(self):
        messages = [msg("m1", "me", at(9, 0), "a")]
        first = build_day_file("2026-11-24", messages, PARTICIPANTS, TZ)
        second = build_day_file("2026-11-24", messages, PARTICIPANTS, TZ)
        self.assertEqual(first["fileHash"], second["fileHash"])

    def test_day_file_carries_required_fields(self):
        day_file = build_day_file("2026-11-24", [msg("m1", "me", at(9, 0), "a")], PARTICIPANTS, TZ)
        for key in ("date", "version", "participants", "messages", "fileHash", "syncedAt"):
            self.assertIn(key, day_file)
        # 评分需要的各维度统计数据随日文件一同落盘
        self.assertIn("stats", day_file)
        self.assertIn("balance", day_file)
        self.assertIn("typeBreakdown", day_file)

    def test_message_timestamp_serialized_as_utc(self):
        day_file = build_day_file("2026-11-24", [msg("m1", "me", at(9, 0), "a")], PARTICIPANTS, TZ)
        self.assertEqual(day_file["messages"][0]["timestamp"], "2026-11-24T01:00:00Z")

    def test_unchanged_content_leaves_file_untouched(self):
        messages = [msg("m1", "me", at(9, 0), "a")]
        with tempfile.TemporaryDirectory() as out:
            first = write_day_file(out, build_day_file("2026-11-24", messages, PARTICIPANTS, TZ))
            self.assertTrue(first["changed"])
            before = os.path.getmtime(first["path"])

            second = write_day_file(out, build_day_file("2026-11-24", messages, PARTICIPANTS, TZ))
            self.assertFalse(second["changed"])
            self.assertEqual(os.path.getmtime(first["path"]), before)

    def test_changed_content_rewrites_file(self):
        with tempfile.TemporaryDirectory() as out:
            write_day_file(out, build_day_file(
                "2026-11-24", [msg("m1", "me", at(9, 0), "a")], PARTICIPANTS, TZ))
            result = write_day_file(out, build_day_file(
                "2026-11-24", [msg("m1", "me", at(9, 0), "a"),
                               msg("m2", "ta", at(9, 5), "b")], PARTICIPANTS, TZ))
            self.assertTrue(result["changed"])
            with open(result["path"], encoding="utf-8") as handle:
                saved = json.load(handle)
            self.assertEqual(len(saved["messages"]), 2)

    def test_one_file_per_day(self):
        messages = [msg("a", "me", at(9, 0, day=24), "x"),
                    msg("b", "ta", at(9, 0, day=25), "y")]
        with tempfile.TemporaryDirectory() as out:
            for date, bucket in bucket_by_date(messages, TZ).items():
                write_day_file(out, build_day_file(date, bucket, PARTICIPANTS, TZ))
            self.assertEqual(sorted(os.listdir(out)),
                             ["2026-11-24.json", "2026-11-25.json"])


PEER = "wxid_peer"


def row(create_time, local_type=1, content="x", sender=PEER, local_id=1):
    """一行解密后数据库记录的中间形态。"""
    return {
        "local_id": local_id,
        "local_type": local_type,
        "create_time": create_time,
        "content": content,
        "sender_username": sender,
    }


class TestSourceAdapter(unittest.TestCase):
    """取数适配层：数据库记录到中间消息结构的转换。"""

    def test_create_time_is_epoch_seconds(self):
        normalized = normalize_record(row(1763000000), PEER, 0)
        self.assertEqual(normalized["timestamp"], 1763000000000)

    def test_skips_records_without_usable_time(self):
        self.assertIsNone(normalize_record(row(None), PEER, 0))
        self.assertIsNone(normalize_record(row("not-a-time"), PEER, 0))

    def test_sender_is_peer_only_when_username_matches(self):
        self.assertEqual(normalize_record(row(1, sender=PEER), PEER, 0)["senderId"], "ta")
        self.assertEqual(normalize_record(row(1, sender="wxid_me"), PEER, 0)["senderId"], "me")
        # 发送者为空表示本人发出，微信不会给对方消息留空
        self.assertEqual(normalize_record(row(1, sender=""), PEER, 0)["senderId"], "me")

    def test_local_type_low_32_bits_select_base_type(self):
        for base, expected in ((1, msgtype.TEXT), (3, msgtype.IMAGE),
                               (34, msgtype.VOICE), (47, msgtype.STICKER),
                               (10000, msgtype.SYSTEM)):
            normalized = normalize_record(row(1, local_type=base), PEER, 0)
            self.assertEqual(normalized["type"], expected, base)

    def test_local_type_high_32_bits_select_sub_type(self):
        # 49 主类型靠子类型细分，子类型存在 local_type 高 32 位
        packed = (6 << 32) | 49
        self.assertEqual(normalize_record(row(1, local_type=packed), PEER, 0)["type"],
                         msgtype.FILE)
        packed = (2000 << 32) | 49
        self.assertEqual(normalize_record(row(1, local_type=packed), PEER, 0)["type"],
                         msgtype.TRANSFER)

    def test_keeps_raw_type_for_unmapped_messages(self):
        packed = (7 << 32) | 8888
        normalized = normalize_record(row(1, local_type=packed), PEER, 0)
        self.assertEqual(normalized["type"], msgtype.OTHER)
        self.assertEqual(normalized["rawType"], "8888/7")

    def test_uses_local_id_as_message_id(self):
        self.assertEqual(normalize_record(row(1, local_id=42), PEER, 0)["id"], "42")
        self.assertEqual(normalize_record(row(1, local_id=None), PEER, 3)["id"], "1000-3")

    def test_group_sender_prefix_stripped_from_content(self):
        self.assertEqual(_strip_group_prefix("wxid_a:\n在吗"), "在吗")
        # 单聊正文没有前缀，冒号换行以外的内容原样保留
        self.assertEqual(_strip_group_prefix("今天 10:00 见"), "今天 10:00 见")

    def test_plain_bytes_content_decoded_as_utf8(self):
        self.assertEqual(_content_to_text("在吗".encode("utf-8"), 0), "在吗")
        self.assertEqual(_content_to_text(None, 0), "")
        self.assertEqual(_content_to_text("在吗", 0), "在吗")


class TestHostApp(unittest.TestCase):
    """宿主应用识别：磁盘访问权限按发起进程所属的应用授予，提示必须指向该应用。"""

    def host_app_with_ancestry(self, lines):
        """用给定的父进程链输出驱动 host_app。"""
        calls = iter(lines)

        def fake_run(cmd, **kwargs):
            class Result:
                stdout = next(calls, "")
            return Result()

        with unittest.mock.patch.object(wechat_source.subprocess, "run", fake_run):
            return wechat_source.host_app()

    def test_names_the_app_bundle_that_owns_the_process(self):
        ancestry = ["900 /bin/zsh", "800 /Applications/Foo.app/Contents/MacOS/Foo"]
        self.assertEqual(self.host_app_with_ancestry(ancestry),
                         "Foo（/Applications/Foo.app）")

    def test_shell_names_are_not_offered_as_the_grant_target(self):
        # 把权限加给 zsh 无效，授予对象必须是应用
        self.assertEqual(self.host_app_with_ancestry(["1 /bin/zsh"]), "运行本脚本的程序")

    def test_falls_back_to_process_name_without_app_ancestor(self):
        self.assertEqual(self.host_app_with_ancestry(["1 launchd"]), "launchd")

    def test_unreadable_ancestry_yields_generic_wording(self):
        self.assertEqual(self.host_app_with_ancestry([""]), "运行本脚本的程序")

    def test_probe_exposes_host_app_for_the_blocker_message(self):
        self.assertIn("hostApp", wechat_source.probe())


def build_message_db(path, table, rows, name2id):
    """按微信解密后消息库的结构建一个库。

    字段与 wechat-cli 自身的查询一致：local_type 低 32 位为主类型、高 32 位为子类型，
    create_time 为 UTC epoch 秒，WCDB_CT_message_content 为 4 时正文是 zstd 帧。
    """
    conn = sqlite3.connect(path)
    try:
        conn.execute(
            f"CREATE TABLE [{table}] (local_id INTEGER, local_type INTEGER, "
            f"create_time INTEGER, real_sender_id INTEGER, message_content BLOB, "
            f"WCDB_CT_message_content INTEGER)"
        )
        conn.executemany(f"INSERT INTO [{table}] VALUES (?,?,?,?,?,?)", rows)
        conn.execute("CREATE TABLE Name2Id (user_name TEXT)")
        conn.executemany("INSERT INTO Name2Id (rowid, user_name) VALUES (?,?)", name2id)
        conn.commit()
    finally:
        conn.close()


class TestFetchMessages(unittest.TestCase):
    """端到端取数：从解密后的库读到中间消息结构。

    用合成库覆盖真实库的结构，使字段名、类型位拆分、区间过滤、分表去重在
    本机未安装取数工具时也可验证。
    """

    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.table = "Msg_" + hashlib.md5(PEER.encode("utf-8")).hexdigest()
        # real_sender_id 1 为对方、2 为本人
        self.name2id = [(1, PEER), (2, "wxid_me")]
        patch = unittest.mock.patch.object(wechat_source, "refresh_decryption",
                                           lambda target: None)
        patch.start()
        self.addCleanup(patch.stop)
        patch = unittest.mock.patch.object(wechat_source, "resolve_username",
                                           lambda target: PEER)
        patch.start()
        self.addCleanup(patch.stop)

    def use_dbs(self, *specs):
        """以若干 (文件名, rows) 建库，并让取数只看到这些库。"""
        paths = []
        for name, rows in specs:
            path = os.path.join(self.tmp.name, name)
            build_message_db(path, self.table, rows, self.name2id)
            paths.append(path)
        patch = unittest.mock.patch.object(wechat_source, "_message_dbs", lambda: paths)
        patch.start()
        self.addCleanup(patch.stop)

    def test_reads_rows_within_range_only(self):
        self.use_dbs(("message_0.db", [
            (1, 1, 1000, 1, b"\xe6\x97\xa9", 0),
            (2, 1, 2000, 2, b"\xe6\x97\xa9", 0),
            (3, 1, 9000, 1, b"\xe6\x99\x9a", 0),
        ]))
        messages = fetch_messages("x", 1500, 8000)
        self.assertEqual([m["id"] for m in messages], ["2"])
        self.assertEqual(messages[0]["senderId"], "me")

    def test_range_endpoints_are_inclusive(self):
        self.use_dbs(("message_0.db", [
            (1, 1, 1000, 1, b"a", 0),
            (2, 1, 2000, 1, b"b", 0),
        ]))
        self.assertEqual(len(fetch_messages("x", 1000, 2000)), 2)

    def test_sender_resolved_through_name2id(self):
        self.use_dbs(("message_0.db", [
            (1, 1, 1000, 1, b"a", 0),
            (2, 1, 1001, 2, b"b", 0),
            (3, 1, 1002, 99, b"c", 0),
        ]))
        messages = fetch_messages("x", 0, 9999)
        # 未登记的 real_sender_id 不是对方，归本人
        self.assertEqual([m["senderId"] for m in messages], ["ta", "me", "me"])

    def test_type_bits_and_content_survive_the_read(self):
        self.use_dbs(("message_0.db", [
            (1, (6 << 32) | 49, 1000, 1, "简历.pdf".encode("utf-8"), 0),
            (2, 3, 1001, 1, b"", 0),
            (3, 10000, 1002, 1, "撤回了一条消息".encode("utf-8"), 0),
        ]))
        messages = fetch_messages("x", 0, 9999)
        self.assertEqual([m["type"] for m in messages],
                         [msgtype.FILE, msgtype.IMAGE, msgtype.SYSTEM])
        self.assertEqual(messages[0]["content"], "简历.pdf")

    def test_messages_from_multiple_dbs_merge_and_sort(self):
        self.use_dbs(
            ("message_0.db", [(7, 1, 5000, 1, b"late", 0)]),
            ("message_1.db", [(3, 1, 1000, 2, b"early", 0)]),
        )
        messages = fetch_messages("x", 0, 9999)
        self.assertEqual([m["id"] for m in messages], ["3", "7"])
        self.assertEqual([m["timestamp"] for m in messages], [1000000, 5000000])

    def test_same_row_in_two_dbs_counted_once(self):
        duplicate = [(1, 1, 1000, 1, b"a", 0)]
        self.use_dbs(("message_0.db", duplicate), ("message_1.db", list(duplicate)))
        self.assertEqual(len(fetch_messages("x", 0, 9999)), 1)

    def test_missing_table_is_reported_not_silently_empty(self):
        path = os.path.join(self.tmp.name, "message_0.db")
        build_message_db(path, "Msg_" + "0" * 32, [], self.name2id)
        patch = unittest.mock.patch.object(wechat_source, "_message_dbs", lambda: [path])
        patch.start()
        self.addCleanup(patch.stop)
        # 找不到消息表与当天没有聊天是两件事，前者按环境未就绪报错
        with self.assertRaises(wechat_source.SourceUnavailable):
            fetch_messages("x", 0, 9999)

    def test_zstd_content_decompressed(self):
        if wechat_source._zstd_backend() is None:
            self.skipTest("本机没有可用的 zstd 解压后端")
        blob = zstd_compress("周末一起吃饭".encode("utf-8"))
        self.use_dbs(("message_0.db", [(1, 1, 1000, 1, blob, 4)]))
        messages = fetch_messages("x", 0, 9999)
        self.assertEqual(messages[0]["content"], "周末一起吃饭")

    def test_zstd_content_without_backend_raises(self):
        self.use_dbs(("message_0.db", [(1, 1, 1000, 1, b"\x28\xb5\x2f\xfd", 4)]))
        patch = unittest.mock.patch.object(wechat_source, "_zstd_backend", lambda: None)
        patch.start()
        self.addCleanup(patch.stop)
        # 压缩正文静默变空串会让字数统计与沟通比基于残缺数据给出看似正常的分值
        with self.assertRaises(wechat_source.SourceUnavailable):
            fetch_messages("x", 0, 9999)


def zstd_compress(payload):
    """用本机可用的后端压缩一段字节，供 zstd 读取路径的测试构造正文。"""
    backend = wechat_source._zstd_backend()
    if backend == "zstandard":
        import zstandard
        return zstandard.ZstdCompressor().compress(payload)
    if backend == "compression.zstd":
        from compression import zstd
        return zstd.compress(payload)
    result = subprocess.run([shutil.which("zstd"), "-q", "-c"],
                            input=payload, capture_output=True, check=True)
    return result.stdout


if __name__ == "__main__":
    unittest.main(verbosity=2)

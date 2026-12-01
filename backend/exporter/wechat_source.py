# -*- coding: utf-8 -*-
"""微信聊天记录的取数适配层。

取数直接读取 wechat-cli 解密后的 SQLite 消息库，把每条记录收敛为统一的中间结构：

    {"id": str, "senderId": "me" | "ta", "timestamp": int(UTC epoch ms),
     "type": MessageType 的 ASCII 名, "content": str, "rawType": str | None}

读库而非解析 wechat-cli 的输出，原因是 `history --format json` 的 messages 是渲染给人
看的展示行（形如 `[2026-11-24 09:00] 玲玲: 在吗`，图片等非文本已被替换为 `[图片]`），
时间只到分钟、没有原始类型号、文本已被折叠空白。评分需要秒级回复间隔、原始消息类型与
未改写的正文，展示行三者都不具备，因此取数走数据库这一唯一完整来源。

数据库结构（与 wechat-cli 自身查询一致）：

    SELECT local_id, local_type, create_time, real_sender_id,
           message_content, WCDB_CT_message_content FROM [Msg_<md5(username)>]

    local_type 低 32 位为主类型、高 32 位为子类型；create_time 为 UTC epoch 秒；
    WCDB_CT_message_content == 4 表示 message_content 是 zstd 压缩帧；
    Name2Id(rowid, user_name) 把 real_sender_id 还原为 username。

解密由 wechat-cli 负责：它把各库解密到自己的缓存目录，并在 _mtimes.json 中记录
「原始库相对路径 -> 解密后文件」的映射。本模块先调用一次 wechat-cli 触发解密，
再按该映射读取解密结果，因此不需要在本项目中实现微信数据库的解密。
"""

from __future__ import annotations

import contextlib
import hashlib
import json
import os
import re
import shutil
import sqlite3
import subprocess
import tempfile
from typing import Dict, List, Optional, Tuple

from . import msgtype

CLI_NAME = "wechat-cli"

# 本机自身的参与者 id，与需求 3.9 日文件示例的 participants 对齐
SELF_ID = "me"
PEER_ID = "ta"

STATE_DIR = os.path.expanduser("~/.wechat-cli")
CONFIG_FILE = os.path.join(STATE_DIR, "config.json")
KEYS_FILE = os.path.join(STATE_DIR, "all_keys.json")
CACHE_DIR = os.path.join(tempfile.gettempdir(), "wechat_cli_cache")
CACHE_INDEX = os.path.join(CACHE_DIR, "_mtimes.json")

WECHAT_DATA_DIR = os.path.expanduser(
    "~/Library/Containers/com.tencent.xinWeChat/Data/Documents/xwechat_files"
)

_MSG_DB_RE = re.compile(r"message_\d+\.db$")
_MSG_TABLE_RE = re.compile(r"^Msg_[0-9a-f]{32}$")

# WCDB 的内容压缩标记：4 表示 message_content 为 zstd 帧
_CONTENT_ZSTD = 4


class SourceUnavailable(RuntimeError):
    """取数前置条件不满足。调用方据此区分「环境未就绪」与「当天无聊天」。"""


def cli_path() -> Optional[str]:
    """导出工具的可执行路径，未安装返回 None。"""
    return shutil.which(CLI_NAME)


def _read_json(path: str) -> Optional[Dict]:
    try:
        with open(path, encoding="utf-8") as handle:
            return json.load(handle)
    except (OSError, json.JSONDecodeError):
        return None


_SHELLS = {"zsh", "bash", "sh", "fish", "login", "python3", "python"}


def host_app() -> str:
    """发起本次执行的宿主应用，用于指明磁盘访问权限该授予谁。

    macOS 的完整磁盘访问权限按发起进程所属的应用授予，不按脚本授予：
    由编辑器或自动化工具的内置终端运行时，持有权限的是那个应用而不是「终端」，
    把权限加给终端则数据依旧读不到。沿父进程链找到第一个 .app 包。
    """
    pid = os.getppid()
    fallback = "运行本脚本的程序"
    for _ in range(12):
        try:
            result = subprocess.run(
                ["ps", "-o", "ppid=,comm=", "-p", str(pid)],
                capture_output=True, text=True, timeout=5, check=False,
            )
        except (OSError, subprocess.SubprocessError):
            return fallback
        parts = (result.stdout or "").split(None, 1)
        if len(parts) < 2:
            return fallback
        parent, command = parts[0], parts[1].strip()
        if ".app/" in command:
            bundle = command.split(".app/")[0] + ".app"
            return f"{os.path.basename(bundle)[:-4]}（{bundle}）"
        name = os.path.basename(command)
        if name and name not in _SHELLS:
            fallback = name
        try:
            pid = int(parent)
        except ValueError:
            return fallback
        if pid <= 1:
            break
    return fallback


def probe() -> Dict:
    """探测取数环境，返回诊断信息。

    不抛异常，使调用方可以在导出前一次性报告全部缺失项而非逐个失败。
    """
    readable = False
    data_error = None
    if os.path.isdir(WECHAT_DATA_DIR):
        try:
            os.listdir(WECHAT_DATA_DIR)
            readable = True
        except OSError as exc:
            data_error = f"{type(exc).__name__}: {exc}"

    return {
        "cliPath": cli_path(),
        "cliInstalled": cli_path() is not None,
        "dataDir": WECHAT_DATA_DIR,
        "dataDirExists": os.path.isdir(WECHAT_DATA_DIR),
        "dataDirReadable": readable,
        "dataDirError": data_error,
        "keysFile": KEYS_FILE,
        "keysExtracted": os.path.exists(KEYS_FILE),
        "decryptedIndex": CACHE_INDEX,
        "decryptedReady": bool(_message_dbs()),
        "zstdDecoder": _zstd_backend(),
        "hostApp": host_app(),
    }


# --------------------------------------------------------------------------
# zstd 解压：消息正文可能以 zstd 帧存储
# --------------------------------------------------------------------------

def _zstd_backend() -> Optional[str]:
    """返回可用的 zstd 解压后端名，没有可用后端返回 None。"""
    try:
        import zstandard  # noqa: F401
        return "zstandard"
    except ImportError:
        pass
    try:
        from compression import zstd  # noqa: F401
        return "compression.zstd"
    except ImportError:
        pass
    if shutil.which("zstd"):
        return "zstd-cli"
    return None


def _zstd_decompress(blob: bytes) -> str:
    """解压 zstd 帧。无可用后端时抛 SourceUnavailable，不返回空串。

    压缩正文静默变成空串会让字数统计与沟通比基于残缺数据得出看似正常的分值，
    因此解压能力缺失按环境未就绪处理。
    """
    backend = _zstd_backend()
    if backend == "zstandard":
        import zstandard
        return zstandard.ZstdDecompressor().decompress(blob).decode("utf-8", "replace")
    if backend == "compression.zstd":
        from compression import zstd
        return zstd.decompress(blob).decode("utf-8", "replace")
    if backend == "zstd-cli":
        result = subprocess.run(
            [shutil.which("zstd"), "-d", "-c", "-q"],
            input=blob, capture_output=True, check=False,
        )
        if result.returncode != 0:
            raise SourceUnavailable(
                f"zstd 解压失败：{result.stderr.decode('utf-8', 'replace').strip()}"
            )
        return result.stdout.decode("utf-8", "replace")
    raise SourceUnavailable(
        "消息正文为 zstd 压缩，当前环境没有可用的解压后端。"
        "安装任一即可：pip3 install zstandard，或 brew install zstd。"
    )


def _content_to_text(blob, compress_flag) -> str:
    """把 message_content 还原为文本。"""
    if blob is None:
        return ""
    if isinstance(blob, str):
        return blob
    if isinstance(blob, (bytes, bytearray)):
        if compress_flag == _CONTENT_ZSTD:
            return _zstd_decompress(bytes(blob))
        return bytes(blob).decode("utf-8", "replace")
    return str(blob)


def _strip_group_prefix(text: str) -> str:
    """群聊正文前缀为「发送者:\\n」，单聊没有该前缀。"""
    head, sep, tail = text.partition(":\n")
    if sep and "\n" not in head:
        return tail
    return text


# --------------------------------------------------------------------------
# 解密后的数据库定位
# --------------------------------------------------------------------------

def _cache_index() -> Dict[str, Dict]:
    """wechat-cli 的解密索引：原始库相对路径 -> {path: 解密后文件}。"""
    index = _read_json(CACHE_INDEX)
    return index if isinstance(index, dict) else {}


def _message_dbs() -> List[str]:
    """已解密的消息库文件路径，按相对路径排序。"""
    paths = []
    for rel_key, info in sorted(_cache_index().items()):
        if not isinstance(info, dict):
            continue
        normalized = rel_key.replace("\\", "/")
        if not normalized.startswith("message/") or not _MSG_DB_RE.search(normalized):
            continue
        path = info.get("path")
        if path and os.path.exists(path):
            paths.append(path)
    return paths


def _contact_db() -> Optional[str]:
    """已解密的联系人库，用于把会话名称解析为 username。"""
    for rel_key, info in _cache_index().items():
        if not isinstance(info, dict):
            continue
        if rel_key.replace("\\", "/").endswith("contact/contact.db"):
            path = info.get("path")
            if path and os.path.exists(path):
                return path
    return None


@contextlib.contextmanager
def _connect(path: str):
    """只读方式打开解密后的库，退出时关闭连接。

    只读保证取数不在他人数据上产生写入或 WAL 变更；由本函数负责关闭，
    使一次导出扫过多个分库后不积压打开的文件描述符。
    """
    conn = sqlite3.connect(f"file:{path}?mode=ro&immutable=1", uri=True)
    try:
        yield conn
    finally:
        conn.close()


def refresh_decryption(target: str) -> None:
    """调用一次 wechat-cli，使其把最新数据解密到缓存，供本模块读取。

    解密需要数据库密钥与完整磁盘访问权限，这两项由 wechat-cli 持有，
    因此解密始终交给它，本模块只消费结果。
    """
    executable = cli_path()
    if executable is None:
        raise SourceUnavailable(
            f"{CLI_NAME} 未安装。安装后重跑：npm install -g @canghe_ai/{CLI_NAME}，"
            f"随后执行 sudo {CLI_NAME} init 提取密钥。"
        )
    result = subprocess.run(
        [executable, "history", target, "--limit", "1", "--format", "json"],
        capture_output=True, text=True, timeout=600, check=False,
    )
    if result.returncode != 0:
        message = (result.stderr or result.stdout or "").strip()
        raise SourceUnavailable(f"{CLI_NAME} 无法读取微信数据：{message}")


# --------------------------------------------------------------------------
# 会话名称 -> username -> 消息表
# --------------------------------------------------------------------------

def resolve_username(target: str) -> str:
    """把微信中显示的会话名称解析为 username。

    依次按 username、备注、昵称精确匹配，再退回唯一的包含匹配；
    多个联系人同时命中时报错而不任选其一，避免导出到错误的人。
    """
    if target.startswith("wxid_") or target.endswith("@chatroom"):
        return target

    path = _contact_db()
    if path is None:
        raise SourceUnavailable(
            f"未找到解密后的联系人库。先执行 sudo {CLI_NAME} init，再重跑本脚本。"
        )

    rows: List[Tuple[str, str, str]] = []
    with _connect(path) as conn:
        for username, nick_name, remark in conn.execute(
            "SELECT username, nick_name, remark FROM contact"
        ):
            rows.append((username or "", nick_name or "", remark or ""))

    needle = target.strip()
    for username, nick_name, remark in rows:
        if needle in (username, remark, nick_name):
            return username

    loose = {
        username for username, nick_name, remark in rows
        if needle and (needle in remark or needle in nick_name)
    }
    if len(loose) == 1:
        return loose.pop()
    if len(loose) > 1:
        raise SourceUnavailable(
            f"会话名称「{target}」匹配到 {len(loose)} 个联系人，"
            f"请在配置的 targets 中填写完整名称或 wxid。"
        )
    raise SourceUnavailable(
        f"联系人中找不到「{target}」。用 {CLI_NAME} sessions 核对微信中的会话名称。"
    )


def _message_tables(username: str) -> List[Tuple[str, str]]:
    """定位该联系人的消息表，返回 (库路径, 表名) 列表。

    消息按 md5(username) 散列分表存放，同一个人的记录可能分布在多个库文件中。
    """
    table = "Msg_" + hashlib.md5(username.encode("utf-8")).hexdigest()
    if not _MSG_TABLE_RE.match(table):
        raise SourceUnavailable(f"消息表名非法：{table}")

    found = []
    for path in _message_dbs():
        try:
            with _connect(path) as conn:
                exists = conn.execute(
                    "SELECT 1 FROM sqlite_master WHERE type='table' AND name=?", (table,)
                ).fetchone()
                if exists:
                    found.append((path, table))
        except sqlite3.Error:
            continue
    return found


def _name2id(conn: sqlite3.Connection) -> Dict[int, str]:
    """real_sender_id -> username。"""
    try:
        return {
            int(rowid): (user_name or "")
            for rowid, user_name in conn.execute("SELECT rowid, user_name FROM Name2Id")
        }
    except sqlite3.Error:
        return {}


# --------------------------------------------------------------------------
# 取数
# --------------------------------------------------------------------------

def normalize_record(record: Dict, peer_username: str, index: int) -> Optional[Dict]:
    """把一行数据库记录转为中间消息结构。

    时间缺失的记录无法归入任何日期，返回 None 由调用方计入跳过数。
    """
    create_time = record.get("create_time")
    if create_time is None:
        return None
    try:
        timestamp = int(create_time) * 1000
    except (TypeError, ValueError):
        return None

    local_type = record.get("local_type") or 0
    try:
        local_type = int(local_type)
    except (TypeError, ValueError):
        local_type = 0
    base_type = local_type & 0xFFFFFFFF
    sub_type = (local_type >> 32) & 0xFFFFFFFF

    mapped = msgtype.map_type(base_type, sub_type)
    content = _strip_group_prefix(record.get("content") or "")

    sender_username = record.get("sender_username") or ""
    sender = PEER_ID if sender_username == peer_username else SELF_ID

    local_id = record.get("local_id")
    message_id = str(local_id) if local_id is not None else f"{timestamp}-{index}"

    message = {
        "id": message_id,
        "senderId": sender,
        "timestamp": timestamp,
        "type": mapped,
        "content": content,
    }
    # 未识别的类型保留原始类型号，供事后补映射
    if mapped == msgtype.OTHER:
        message["rawType"] = f"{base_type}/{sub_type}" if sub_type else str(base_type)
    return message


def fetch_messages(target: str, start_ts: int, end_ts: int) -> List[Dict]:
    """取指定目标在 [start_ts, end_ts] 区间的消息，返回中间消息结构数组。

    start_ts / end_ts 为 UTC epoch 秒，由调用方按权威时区换算，
    使日期归属不受本机时区影响。
    """
    refresh_decryption(target)
    peer_username = resolve_username(target)
    tables = _message_tables(peer_username)
    if not tables:
        raise SourceUnavailable(
            f"未找到「{target}」的消息表。该联系人可能尚无聊天记录，"
            f"或 {CLI_NAME} 尚未解密对应的消息库。"
        )

    messages: List[Dict] = []
    seen = set()
    for path, table in tables:
        with _connect(path) as conn:
            id_to_username = _name2id(conn)
            rows = conn.execute(
                f"SELECT local_id, local_type, create_time, real_sender_id, "
                f"message_content, WCDB_CT_message_content FROM [{table}] "
                f"WHERE create_time >= ? AND create_time <= ? ORDER BY create_time",
                (int(start_ts), int(end_ts)),
            ).fetchall()

        for index, row in enumerate(rows):
            local_id, local_type, create_time, real_sender_id, blob, compress_flag = row
            record = {
                "local_id": local_id,
                "local_type": local_type,
                "create_time": create_time,
                "content": _content_to_text(blob, compress_flag),
                "sender_username": id_to_username.get(
                    int(real_sender_id) if real_sender_id is not None else -1, ""
                ),
            }
            message = normalize_record(record, peer_username, index)
            if message is None:
                continue
            # 同一条消息可能同时存在于多个分表，按 (表, local_id) 去重
            key = (table, message["id"])
            if key in seen:
                continue
            seen.add(key)
            messages.append(message)

    messages.sort(key=lambda item: item["timestamp"])
    return messages


def list_sessions(limit: int = 1000) -> List[Dict]:
    """列出最近会话，供核对配置的目标名称是否与微信中的名称一致。"""
    executable = cli_path()
    if executable is None:
        raise SourceUnavailable(f"{CLI_NAME} 未安装。")
    result = subprocess.run(
        [executable, "sessions", "--limit", str(limit), "--format", "json"],
        capture_output=True, text=True, timeout=300, check=False,
    )
    if result.returncode != 0:
        raise SourceUnavailable(f"{CLI_NAME} sessions 失败：{result.stderr.strip()}")
    try:
        payload = json.loads(result.stdout or "[]")
    except json.JSONDecodeError:
        return []
    if isinstance(payload, dict):
        payload = payload.get("sessions") or payload.get("data") or []
    return [item for item in payload if isinstance(item, dict)]

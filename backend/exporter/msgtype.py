# -*- coding: utf-8 -*-
"""微信原始消息类型到需求文档 14.18 MessageType 的映射。

需求文档 14 章是枚举的唯一事实来源。14.18 的 13 个成员为：
文本、图片、语音、视频、表情、链接、文件、系统消息、位置、红包、转账、通话记录、其他。

中文成员在代码与传输格式中以 ASCII 标识符表达（tests/check_enums.py 的对照口径），
日文件的 `type` 字段取 ASCII 枚举名，与需求 3.9 的日文件示例 `"type": "TEXT"` 一致。

本模块把微信数据库的 (type, subType) 二元组收敛到这 13 个成员之一。
映射不到的组合归入 OTHER 并由调用方保留原始类型号，使新增的微信消息类型不丢数据，
也便于事后统计哪些未识别类型需要补映射。
"""

from __future__ import annotations

# 需求文档 14.18 的 13 个成员
TEXT = "TEXT"
IMAGE = "IMAGE"
VOICE = "VOICE"
VIDEO = "VIDEO"
STICKER = "STICKER"
LINK = "LINK"
FILE = "FILE"
SYSTEM = "SYSTEM"
LOCATION = "LOCATION"
RED_PACKET = "RED_PACKET"
TRANSFER = "TRANSFER"
CALL = "CALL"
OTHER = "OTHER"

ALL_TYPES = (
    TEXT, IMAGE, VOICE, VIDEO, STICKER, LINK, FILE,
    SYSTEM, LOCATION, RED_PACKET, TRANSFER, CALL, OTHER,
)

# ASCII 枚举名到 14.18 中文成员名的对照，供日志与人工核对使用
CN_LABEL = {
    TEXT: "文本",
    IMAGE: "图片",
    VOICE: "语音",
    VIDEO: "视频",
    STICKER: "表情",
    LINK: "链接",
    FILE: "文件",
    SYSTEM: "系统消息",
    LOCATION: "位置",
    RED_PACKET: "红包",
    TRANSFER: "转账",
    CALL: "通话记录",
    OTHER: "其他",
}

# 需求 6.3：非 TEXT 消息送 AI 时以类型占位符替代原内容
PLACEHOLDER = {
    IMAGE: "[图片]",
    VOICE: "[语音]",
    VIDEO: "[视频]",
    STICKER: "[表情]",
    LINK: "[链接]",
    FILE: "[文件]",
    LOCATION: "[位置]",
    RED_PACKET: "[红包]",
    TRANSFER: "[转账]",
    CALL: "[通话记录]",
    SYSTEM: "[系统消息]",
    OTHER: "[其他]",
}

# 微信主类型号 -> MessageType
_BY_TYPE = {
    1: TEXT,
    3: IMAGE,
    34: VOICE,
    43: VIDEO,
    47: STICKER,
    48: LOCATION,
    42: LINK,          # 名片，归入链接类
    50: CALL,          # 语音 / 视频通话
    10000: SYSTEM,
    10002: SYSTEM,
}

# 主类型 49（AppMessage）靠 subType 细分
_APP_SUBTYPE = {
    1: LINK,
    3: LINK,           # 音乐分享
    4: LINK,
    5: LINK,
    6: FILE,
    8: STICKER,
    19: LINK,          # 合并转发的聊天记录
    33: LINK,          # 小程序
    36: LINK,
    57: TEXT,          # 引用回复，正文为文本
    63: LINK,          # 视频号
    2000: TRANSFER,
    2001: RED_PACKET,
}

APP_SUBTYPE_TRANSFER = 2000
APP_SUBTYPE_RED_PACKET = 2001


def map_type(raw_type, raw_sub_type=0) -> str:
    """把微信的 (type, subType) 映射为 14.18 的 ASCII 枚举名。

    无法识别的组合返回 OTHER，由调用方把原始类型号写入 rawType 字段留痕。
    """
    try:
        t = int(raw_type)
    except (TypeError, ValueError):
        return OTHER
    try:
        st = int(raw_sub_type or 0)
    except (TypeError, ValueError):
        st = 0

    if t == 49:
        return _APP_SUBTYPE.get(st, LINK)
    return _BY_TYPE.get(t, OTHER)


def is_system(message_type: str) -> bool:
    """系统消息不计入任何统计项，也不参与连续对话段判定（需求 6.1）。"""
    return message_type == SYSTEM


def counts_chars(message_type: str) -> bool:
    """只有 TEXT 类型参与中文汉字与拉丁字母计数，其余类型字数计 0（需求 6.1）。"""
    return message_type == TEXT

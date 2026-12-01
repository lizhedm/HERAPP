"""AI 评估提示词组装。稳定模板位于前部以利于供应商前缀缓存。"""

from __future__ import annotations

import json
import re
from collections.abc import Mapping, Sequence
from pathlib import Path
from typing import Any, cast
from xml.etree import ElementTree

from app.mask import mask_text

_PROMPT_DIR = Path(__file__).resolve().parent.parent / "prompts"
_WECHAT_XML = re.compile(r"^(?:<\?xml\b|<(?:msg|appmsg|sysmsg|voipmsg)\b)")
_NON_TEXT = {
    "IMAGE": "[图片]",
    "VOICE": "[语音]",
    "VIDEO": "[视频]",
    "STICKER": "[表情]",
    "LINK": "[链接]",
    "FILE": "[文件]",
    "LOCATION": "[位置]",
    "RED_PACKET": "[红包]",
    "TRANSFER": "[转账]",
    "CALL": "[通话记录]",
    "SYSTEM": "[系统消息]",
    "OTHER": "[其他]",
}


def _template(version: str = "v1") -> dict[str, Any]:
    path = _PROMPT_DIR / f"{version}.json"
    try:
        return cast(dict[str, Any], json.loads(path.read_text(encoding="utf-8")))
    except (OSError, ValueError) as exc:
        raise ValueError(f"unknown prompt version: {version}") from exc


def _text_body(content: str) -> str:
    text = content.strip()
    if not _WECHAT_XML.match(text):
        return text
    if "<!DOCTYPE" in text:
        return ""
    try:
        root = ElementTree.fromstring(text)
    except ElementTree.ParseError:
        return ""
    path = "title" if root.tag == "appmsg" else "appmsg/title"
    return (root.findtext(path) or "").strip()


def build_prompt(
    date: str,
    messages: Sequence[Mapping[str, Any]],
    participants: Sequence[Mapping[str, Any]] | None = None,
    stats: Mapping[str, Any] | None = None,
    version: str = "v1",
) -> list[dict[str, str]]:
    """返回 OpenAI chat messages；原始文本只在此处复制并脱敏。"""
    template = _template(version)
    rules = template["rules"]
    rule_lines = rules if isinstance(rules, list) else [rules]
    stable = "\n".join([template["system"], template["input"], *rule_lines])
    stable += "\n输出示例(JSON): " + json.dumps(template["output"], ensure_ascii=False, separators=(",", ":"))
    body: list[dict[str, Any]] = []
    char_count = 0
    for message in messages:
        kind = str(message.get("type", "OTHER")).upper()
        if kind == "TEXT":
            text = _text_body(str(message.get("content", "")))
            content = mask_text(text) if text else "[消息]"
            char_count += len(text)
        else:
            content = _NON_TEXT.get(kind, "[其他]")
        body.append(
            {
                "id": str(message.get("id", "")),
                "senderId": str(message.get("senderId", "")),
                "timestamp": str(message.get("timestamp", "")),
                "type": kind,
                "content": content,
            }
        )
    dynamic = {
        "date": date,
        "participants": list(participants or []),
        "stats": dict(stats or {}),
        "messageCount": len(messages),
        "textCharCount": char_count,
        "messages": body,
    }
    return [
        {"role": "system", "content": stable},
        {"role": "user", "content": json.dumps(dynamic, ensure_ascii=False, separators=(",", ":"))},
    ]


def assemble_prompt(*args: Any, **kwargs: Any) -> str:
    """将 chat 消息压平成便于日志/测试检查的提示词文本。"""
    return "\n".join(message["content"] for message in build_prompt(*args, **kwargs))

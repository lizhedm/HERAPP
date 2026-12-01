"""本文件由 tests/generate.py 从 tests/registry/ 生成，测试函数与用例 ID 一一对应。

用例的 given / when / then 见各函数注释，断言在此实现。
实现一条用例时删除该条的 skip 标记。
"""

import json

from app.ai import EMOTION_TYPES, parse_evaluation
from app.prompts import build_prompt


def test_sys_backend_012():
    """非文本占位符"""
    # SYS-BACKEND-012 [P1] 非文本消息以类型占位符送入提示词，条数照常计入
    # 需求 REQ-16-36 / 章节 6.6
    # 屏幕 D1
    # given: 某日消息含图片、语音、视频、红包、转账、通话记录
    # when: 构建 AI 提示词的消息序列
    # then: 文本类型传脱敏后文本，其余类型传对应的类型占位符
    # then: 各类型消息条数照常计入互动统计，字数计 0
    # then: 提示词仅要求输出 JSON 本体
    messages = [
        {"id": "1", "senderId": "me", "timestamp": "t", "type": "TEXT", "content": "电话13812345678"},
        {"id": "2", "senderId": "ta", "timestamp": "t", "type": "IMAGE", "content": "原图"},
        {"id": "3", "senderId": "ta", "timestamp": "t", "type": "VOICE", "content": "录音"},
    ]
    prompt = build_prompt("2026-01-01", messages)
    body = json.loads(prompt[1]["content"])
    assert body["messageCount"] == 3
    assert body["textCharCount"] == len(messages[0]["content"])
    assert body["messages"][0]["content"] == "电话[手机号]"
    assert body["messages"][1]["content"] == "[图片]"
    assert "JSON" in prompt[0]["content"]


def test_prompt_contains_requirements_for_balanced_relationship_evaluation():
    prompt = build_prompt("2026-01-01", [], version="v2")
    system = prompt[0]["content"]
    assert "只根据输入消息" in system
    assert "overallScore" in system
    assert "emotionType" in system
    assert all(emotion in system for emotion in EMOTION_TYPES)
    assert "不要输出 Markdown" in system
    assert "不要编造" in system
    example = json.loads(system.split("输出示例(JSON): ", 1)[1])
    assert example["promptVersion"] == "v2"
    parse_evaluation(json.dumps(example))


def test_v3_prompt_has_stable_dimensions_and_bounded_evidence_lists():
    prompt = json.loads(build_prompt("2026-01-01", [], version="v3")[1]["content"])
    system = build_prompt("2026-01-01", [], version="v3")[0]["content"]
    assert "当天整体互动质量" in system
    assert "最多 2 条" in system
    assert "promptVersion 固定为 v3" in system
    assert prompt["messageCount"] == 0


def test_quote_reply_sends_only_masked_reply_body():
    reply = "电话 & 13812345678"
    messages = [
        {
            "type": "TEXT",
            "content": '<msg><appmsg><title>电话 &amp; 13812345678</title>'
            '<refermsg><content>旧内容</content></refermsg><appattach token="private"/></appmsg></msg>',
        },
        {"type": "TEXT", "content": "<msg><appmsg><title>残缺"},
    ]
    body = json.loads(build_prompt("2026-01-01", messages, version="v2")[1]["content"])
    assert [m["content"] for m in body["messages"]] == ["电话 & [手机号]", "[消息]"]
    assert body["textCharCount"] == len(reply)

"""本文件由 tests/generate.py 从 tests/registry/ 生成，测试函数与用例 ID 一一对应。

用例的 given / when / then 见各函数注释，断言在此实现。
实现一条用例时删除该条的 skip 标记。
"""

import asyncio
import json
import time

import httpx
import pytest
from conftest import AUTH, make_settings, message, write_day
from fastapi.testclient import TestClient

from app.ai import DeepSeekClient, parse_evaluation
from app.config import Settings
from app.main import create_app


def test_sys_backend_005():
    """JSON 解析失败处理"""
    # SYS-BACKEND-005 [P0] AI 输出 JSON 解析失败记录失败状态并保留重试入口
    # 需求 REQ-16-13 / 章节 6.2
    # 屏幕 D4
    # given: AI 返回非 JSON 或字段缺失的响应
    # when: 解析评估结果
    # then: 评估状态置为失败，不写入部分结果
    # then: 日详情展示评估失败状态与重试入口
    # then: 同步与对话流继续可用
    with pytest.raises(ValueError):
        parse_evaluation("not json")
    with pytest.raises(ValueError):
        parse_evaluation('{"overallScore": 101}')


def test_deepseek_runtime_repairs_json_and_preserves_evaluation(tmp_path, monkeypatch):
    date = "2020-01-02"
    settings = make_settings(tmp_path, ai_api_key="fixture-key", ai_base_url="https://deepseek.test")
    write_day(settings.days_dir, date, [
        message(1, content="手机号 13800138000"), message(2, kind="IMAGE", content="原始媒体字段")
    ])
    requests = []
    replies = [
        "",
        json.dumps({"overallScore": 85, "emotionType": "HAPPY", "emotionScore": 81, "intimacyScore": 82,
                    "summary": "合成示例", "highlights": [], "funMoments": []}),
        "", "",
    ]

    def upstream(request):
        assert request.headers["Authorization"] == "Bearer fixture-key"
        if request.url.path == "/models":
            return httpx.Response(200, json={"data": [{"id": settings.ai_model}]})
        assert request.url.path == "/chat/completions"
        requests.append(json.loads(request.content))
        return httpx.Response(200, json={"choices": [{"message": {"content": replies.pop(0)}}]})

    monkeypatch.setattr("app.runtime.DeepSeekClient", lambda *args, **kwargs:
                        DeepSeekClient(*args, **kwargs, transport=httpx.MockTransport(upstream)))
    with TestClient(create_app(settings)) as client:
        assert client.get("/v1/health", headers=AUTH).json()["detail"]["evaluator"] == "READY"
        for index, state in enumerate(("done", "failed")):
            assert client.post("/v1/evaluations/enqueue", json={"dates": [date], "force": bool(index)},
                               headers=AUTH).status_code == 200
            until = time.monotonic() + 4
            while not client.get("/v1/evaluations/progress", headers=AUTH).json()[state]:
                assert time.monotonic() < until
                time.sleep(0.025)
            evaluation = client.get("/v1/evaluations", headers=AUTH).json()["evaluations"][0]
            assert evaluation["status"] == "SUCCESS"
            assert evaluation["overallScore"] == 85
            assert evaluation["evalVersion"] == 1
        assert evaluation["failReason"] == "AI JSON 解析失败"
    assert len(requests) == 4
    assert requests[0]["response_format"] == {"type": "json_object"}
    assert len(requests[1]["messages"]) == len(requests[0]["messages"]) + 1
    prompt = json.dumps(requests[0], ensure_ascii=False)
    assert "13800138000" not in prompt and "原始媒体字段" not in prompt


def test_permanent_ai_errors_do_not_retry_or_expose_response_body():
    attempts = []

    def upstream(request):
        attempts.append(request)
        return httpx.Response(401, json={"secret": "never-return-this"})

    client = DeepSeekClient("https://deepseek.test", "deepseek-flash", "fixture-key",
                           transport=httpx.MockTransport(upstream))
    with pytest.raises(RuntimeError, match="401") as exc:
        asyncio.run(client.complete([]))
    assert len(attempts) == 1
    assert "never-return-this" not in str(exc.value)


def test_key_alone_uses_official_deepseek_endpoint(monkeypatch):
    monkeypatch.delenv("LINGLING_AI_BASE_URL", raising=False)
    monkeypatch.setenv("LINGLING_AI_API_KEY", "fixture-key")
    assert Settings.from_env().ai_base_url == "https://api.deepseek.com"


def test_transient_ai_errors_use_one_retry_budget(monkeypatch):
    outcomes = iter((429, 503, None, 200))
    delays = []

    async def sleep(delay):
        delays.append(delay)

    def upstream(request):
        code = next(outcomes)
        if code is None:
            raise httpx.ReadTimeout("upstream timeout", request=request)
        return httpx.Response(code, json={"choices": [{"message": {"content": "{}"}}]})

    monkeypatch.setattr("app.ai.asyncio.sleep", sleep)
    monkeypatch.setattr("app.ai.random.uniform", lambda *_: 0)
    client = DeepSeekClient("https://deepseek.test", "deepseek-flash", "fixture-key",
                           retry_count=3, transport=httpx.MockTransport(upstream))
    assert asyncio.run(client.complete([])) == "{}"
    assert delays == [2, 5, 11]

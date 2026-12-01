"""DeepSeek 客户端与单日 JSON 结果解析。"""

from __future__ import annotations

import asyncio
import json
import random
import re
from dataclasses import dataclass
from typing import Any

import httpx

EMOTION_TYPES = frozenset(
    {
        "HAPPY",
        "CALM",
        "EXCITED",
        "AFFECTIONATE",
        "TOUCHED",
        "DOTING",
        "EXPECTANT",
        "HEALED",
        "PLAYFUL",
        "PROUD",
        "GRATEFUL",
        "RELIEVED",
        "NOSTALGIC",
        "BORED",
        "TIRED",
        "DOWN",
        "SAD",
        "ANXIOUS",
        "ANGRY",
        "IRRITABLE",
        "DISAPPOINTED",
        "WRONGED",
        "AWKWARD",
        "SURPRISED",
        "HELPLESS",
        "JEALOUS",
        "GUILTY",
        "CONFLICTED",
        "INDIFFERENT",
        "NEUTRAL",
    }
)
_EMOTION_LABELS = {
    "开心": "HAPPY",
    "平静": "CALM",
    "兴奋": "EXCITED",
    "亲昵": "AFFECTIONATE",
    "感动": "TOUCHED",
    "宠溺": "DOTING",
    "期待": "EXPECTANT",
    "治愈": "HEALED",
    "调皮": "PLAYFUL",
    "骄傲": "PROUD",
    "感激": "GRATEFUL",
    "释然": "RELIEVED",
    "怀念": "NOSTALGIC",
    "无聊": "BORED",
    "疲惫": "TIRED",
    "低落": "DOWN",
    "难过": "SAD",
    "焦虑": "ANXIOUS",
    "生气": "ANGRY",
    "烦躁": "IRRITABLE",
    "失望": "DISAPPOINTED",
    "委屈": "WRONGED",
    "尴尬": "AWKWARD",
    "惊讶": "SURPRISED",
    "无奈": "HELPLESS",
    "吃醋": "JEALOUS",
    "愧疚": "GUILTY",
    "纠结": "CONFLICTED",
    "冷淡": "INDIFFERENT",
    "中性": "NEUTRAL",
}


@dataclass(frozen=True)
class ParsedEvaluation:
    overall_score: int
    emotion_type: str
    emotion_score: int
    intimacy_score: int
    summary: str
    highlights: list[str]
    fun_moments: list[str]
    observations: dict[str, list[str]]


def _json_candidates(raw: str) -> list[str]:
    text = raw.strip()
    candidates = [text]
    fenced = re.search(r"```(?:json)?\s*(.*?)\s*```", text, flags=re.S | re.I)
    if fenced:
        candidates.append(fenced.group(1).strip())
    start, end = text.find("{"), text.rfind("}")
    if start >= 0 and end > start:
        candidates.append(text[start : end + 1])
    return list(dict.fromkeys(candidates))


def parse_evaluation(raw: str, *, summary_max: int = 120, highlights_max: int = 2) -> ParsedEvaluation:
    if not raw or not raw.strip():
        raise ValueError("empty AI response")
    value: Any = None
    for candidate in _json_candidates(raw):
        try:
            value = json.loads(candidate)
            break
        except (TypeError, ValueError):
            continue
    if not isinstance(value, dict):
        raise ValueError("AI response is not a JSON object")

    def field(name: str) -> Any:
        snake = re.sub(r"(?<!^)(?=[A-Z])", "_", name).lower()
        return value.get(name, value.get(snake))

    def score(name: str) -> int:
        v = field(name)
        if isinstance(v, bool) or not isinstance(v, int) or not 0 <= v <= 100:
            raise ValueError(f"invalid {name}")
        return v

    raw_emotion = field("emotionType")
    emotion = _EMOTION_LABELS.get(raw_emotion, raw_emotion) if isinstance(raw_emotion, str) else raw_emotion
    if not isinstance(emotion, str) or emotion not in EMOTION_TYPES:
        raise ValueError("invalid emotionType")

    def strings(name: str) -> list[str]:
        v = field(name)
        if v is None:
            v = []
        if not isinstance(v, list) or any(not isinstance(x, str) for x in v):
            raise ValueError(f"invalid {name}")
        return v[:highlights_max]

    observations = {
        key: strings(key)
        for key in ("supportSignals", "topics", "risks")
    }

    summary = field("summary")
    if summary is None:
        summary = ""
    if not isinstance(summary, str):
        raise ValueError("invalid summary")
    return ParsedEvaluation(
        score("overallScore"),
        emotion,
        score("emotionScore"),
        score("intimacyScore"),
        summary[:summary_max],
        strings("highlights"),
        strings("funMoments"),
        observations,
    )


class DeepSeekRequestError(RuntimeError):
    """可以对外报告的上游请求错误。"""


class DeepSeekOutputError(ValueError):
    """上游返回的内容无法解析为评估。"""


def public_failure_reason(reason: str | None) -> str | None:
    if reason is None or reason in {"AI JSON 解析失败", "AI 请求超时", "AI 连接失败", "AI 尚未配置"}:
        return reason
    if re.fullmatch(r"AI HTTP [1-5]\d\d", reason):
        return reason
    return "评估处理失败"


class DeepSeekClient:
    def __init__(
        self, base_url: str, model: str, api_key: str, *, timeout: float = 30, retry_count: int = 2,
        transport: httpx.AsyncBaseTransport | None = None,
    ) -> None:
        self.base_url, self.model, self.api_key, self.timeout, self.retry_count = (
            base_url.rstrip("/"),
            model,
            api_key,
            timeout,
            retry_count,
        )
        self.transport = transport

    async def complete(self, messages: list[dict[str, str]]) -> str:
        if not self.base_url or not self.api_key:
            raise DeepSeekRequestError("AI 尚未配置")
        headers = {"Authorization": f"Bearer {self.api_key}", "Content-Type": "application/json"}
        payload = {"model": self.model, "messages": messages, "response_format": {"type": "json_object"}}
        async with httpx.AsyncClient(timeout=self.timeout, transport=self.transport) as client:
            for attempt in range(self.retry_count + 1):
                try:
                    response = await client.post(
                        f"{self.base_url}/chat/completions", headers=headers, json=payload
                    )
                except httpx.TimeoutException:
                    reason = "AI 请求超时"
                except httpx.TransportError:
                    reason = "AI 连接失败"
                else:
                    code = response.status_code
                    if code == 200:
                        try:
                            content = response.json()["choices"][0]["message"]["content"]
                        except (ValueError, KeyError, IndexError, TypeError):
                            return ""
                        return content if isinstance(content, str) else ""
                    reason = f"AI HTTP {code}"
                    if code != 429 and not 500 <= code < 600:
                        raise DeepSeekRequestError(reason)
                if attempt == self.retry_count:
                    raise DeepSeekRequestError(reason)
                await asyncio.sleep((2, 5, 11)[min(attempt, 2)] + random.uniform(0, 0.25))
        raise DeepSeekRequestError("AI 请求失败")

    async def complete_json(self, messages: list[dict[str, str]]) -> ParsedEvaluation:
        """解析失败时追加一次只输出 JSON 的修复请求。"""
        raw = await self.complete(messages)
        try:
            return parse_evaluation(raw)
        except ValueError:
            repair = [
                *messages,
                {"role": "user", "content": "上一轮输出无效。只输出 JSON 本体，不要 Markdown 或解释文字。"},
            ]
            try:
                return parse_evaluation(await self.complete(repair))
            except ValueError as second_error:
                raise DeepSeekOutputError("AI JSON 解析失败") from second_error

    async def model_available(self) -> bool:
        if not self.base_url or not self.api_key:
            return False
        try:
            async with httpx.AsyncClient(timeout=self.timeout, transport=self.transport) as client:
                response = await client.get(
                    f"{self.base_url}/models", headers={"Authorization": f"Bearer {self.api_key}"}
                )
            if response.status_code != 200:
                return False
            data = response.json()
            models = data.get("data", []) if isinstance(data, dict) else []
            return isinstance(models, list) and any(
                isinstance(item, dict) and item.get("id") == self.model for item in models
            )
        except (httpx.HTTPError, ValueError):
            return False

"""后端测试的共用构造：临时数据目录、日文件、封面原图与带令牌的客户端。"""

from __future__ import annotations

import hashlib
import io
import json
from collections.abc import Iterator
from pathlib import Path
from typing import Any

import pytest
from fastapi import FastAPI
from fastapi.testclient import TestClient
from PIL import Image, ImageDraw

from app.config import DEFAULT_CORS_ORIGIN_REGEX, Settings
from app.main import create_app
from app.runtime import Runtime

TOKEN = "test-token"
AUTH = {"Authorization": f"Bearer {TOKEN}"}

REAL_DEFAULT_COVER = Path(__file__).resolve().parent.parent / "images" / "default.png"
PNG_SIGNATURE = b"\x89PNG\r\n\x1a\n"


def message(i: int, sender: str = "me", kind: str = "TEXT", content: str = "早安") -> dict[str, Any]:
    return {
        "id": f"m{i}",
        "senderId": sender,
        "timestamp": f"2026-11-01T0{i % 10}:00:00Z",
        "type": kind,
        "content": content,
    }


def write_day(days_dir: Path, date: str, messages: list[dict[str, Any]]) -> str:
    """按导出管线的形态写一个日文件，返回其 fileHash。"""
    days_dir.mkdir(parents=True, exist_ok=True)
    material = json.dumps(messages, ensure_ascii=False, sort_keys=True, separators=(",", ":"))
    file_hash = hashlib.sha256(f"{date}|{material}".encode()).hexdigest()
    body = {
        "date": date,
        "version": 1,
        "timezone": "Asia/Shanghai",
        "participants": [{"id": "me", "name": "我"}, {"id": "ta", "name": "TA"}],
        "messages": messages,
        "fileHash": file_hash,
        "syncedAt": f"{date}T23:00:00Z",
    }
    (days_dir / f"{date}.json").write_text(json.dumps(body, ensure_ascii=False), encoding="utf-8")
    return file_hash


def chat(n: int = 6) -> list[dict[str, Any]]:
    return [message(i, "me" if i % 2 == 0 else "ta") for i in range(n)]


def synthetic_cover(seed: int = 0) -> bytes:
    """与 default.png 同尺寸、带大面积透明区域的 RGBA PNG，CI 未取回 LFS 原图时使用。"""
    image = Image.new("RGBA", (1199, 1312), (0, 0, 0, 0))
    draw = ImageDraw.Draw(image)
    draw.ellipse((200, 260, 1000, 1100), fill=(240, 180 - seed, 190, 255))
    draw.rectangle((520, 80, 680, 300), fill=(90 + seed, 140, 200, 255))
    buffer = io.BytesIO()
    image.save(buffer, format="PNG")
    return buffer.getvalue()


def default_cover_bytes() -> bytes:
    """优先用仓库内的真实原图；它是 LFS 指针文本或缺失时回落合成图。"""
    if REAL_DEFAULT_COVER.is_file():
        raw = REAL_DEFAULT_COVER.read_bytes()
        if raw.startswith(PNG_SIGNATURE):
            return raw
    return synthetic_cover()


def make_settings(root: Path, **overrides: Any) -> Settings:
    values: dict[str, Any] = {
        "data_dir": root / "data",
        "days_dir": root / "days",
        "cover_dir": root / "images",
        "tokens": (TOKEN,),
        "timezone": "Asia/Shanghai",
        "prompt_version": "v1",
        "max_dates_per_sync": 300,
        "cors_origin_regex": DEFAULT_CORS_ORIGIN_REGEX,
    }
    values.update(overrides)
    return Settings(**values)


def runtime_of(client: TestClient) -> Runtime:
    """取应用内的进程单例，用于直接驱动巡检或读取派生计数。"""
    app = client.app
    assert isinstance(app, FastAPI)
    runtime: Runtime = app.state.runtime
    return runtime


@pytest.fixture
def settings(tmp_path: Path) -> Settings:
    # 不放封面原图：多数用例不关心封面，省去每个用例的编码耗时。
    return make_settings(tmp_path)


@pytest.fixture
def client(settings: Settings) -> Iterator[TestClient]:
    with TestClient(create_app(settings)) as test_client:
        yield test_client

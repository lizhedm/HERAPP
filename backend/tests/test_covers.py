"""本文件由 tests/generate.py 从 tests/registry/ 生成，测试函数与用例 ID 一一对应。

用例的 given / when / then 见各函数注释，断言在此实现。
实现一条用例时删除该条的 skip 标记。
"""

import hashlib
import io
from pathlib import Path
from typing import Any

import pytest
from conftest import (
    AUTH,
    chat,
    default_cover_bytes,
    make_settings,
    message,
    runtime_of,
    synthetic_cover,
    write_day,
)
from fastapi.testclient import TestClient
from PIL import Image

from app.config import Settings
from app.main import create_app

LFS_POINTER = (
    b"version https://git-lfs.github.com/spec/v1\n"
    b"oid sha256:4d7a214614ab2935c943f9e0ff69d22eadbb8f32b1258daaa5e2ca24d17e2393\n"
    b"size 2048123\n"
)


def _covers(client: TestClient) -> dict[str, Any]:
    response = client.get("/v1/covers", params={"from": "2026-11-01", "to": "2026-11-30"}, headers=AUTH)
    assert response.status_code == 200
    body: dict[str, Any] = response.json()
    return body


def _derived(settings: Settings) -> list[Path]:
    return sorted(settings.cover_cache_dir.glob("*.webp"))


def test_sys_cover_003(tmp_path: Path, monkeypatch: pytest.MonkeyPatch) -> None:
    """封面分配与派生"""
    # SYS-COVER-003 [P0] 后端启动时派生保留透明通道的 WebP，按日期分配封面
    # 需求 REQ-16-33 / 章节 5.2
    # given: backend/images/default.png 存在，同步区间内有消息日期与零消息日期
    # when: 启动后端，请求 GET /v1/covers?from&to 与 GET /v1/covers/{coverId}，随后替换原图并执行巡检
    # then: 启动完成后派生文件已存在，请求路径不重新编码
    # then: 分配表只含有消息的日期，本期 coverId 均为 default
    # then: 封面图为长边 1080 像素的 WebP，保留透明通道
    # then: 响应头 ETag 等于分配表中的 contentHash，带 If-None-Match 时返回 304
    # then: 替换原图后巡检派生新文件、删除旧文件，contentHash 与 coverVersion 均变化
    # then: 原图为 LFS 指针文本时 /v1/health 报告封面原图不可解码
    # then: 不存在的 coverId 返回 404，缺少令牌返回 401
    settings = make_settings(tmp_path)
    settings.cover_dir.mkdir(parents=True)
    original = settings.cover_dir / "default.png"
    original.write_bytes(default_cover_bytes())
    write_day(settings.days_dir, "2026-11-01", chat())
    write_day(settings.days_dir, "2026-11-02", chat(3))
    # 零消息的两种形态：只含系统消息、消息数组为空。
    write_day(settings.days_dir, "2026-11-03", [message(0, kind="SYSTEM", content="你撤回了一条消息")])
    write_day(settings.days_dir, "2026-11-04", [])

    with TestClient(create_app(settings)) as client:
        runtime = runtime_of(client)

        # 启动完成即已派生，之后的请求只读文件。
        first_files = _derived(settings)
        assert len(first_files) == 1
        assert runtime.covers.encodes == 1

        listing = _covers(client)
        covers = listing["covers"]
        assert [c["date"] for c in covers] == ["2026-11-01", "2026-11-02"]
        assert {c["coverId"] for c in covers} == {"default"}
        content_hash = covers[0]["contentHash"]
        cover_version = listing["coverVersion"]

        image = client.get("/v1/covers/default", headers=AUTH)
        assert image.status_code == 200
        assert image.headers["content-type"] == "image/webp"
        assert "immutable" in image.headers["cache-control"]
        assert runtime.covers.encodes == 1

        decoded = Image.open(io.BytesIO(image.content))
        assert decoded.format == "WEBP"
        assert max(decoded.size) == 1080
        assert decoded.mode == "RGBA"
        alpha_min, _ = decoded.getchannel("A").getextrema()
        assert alpha_min < 255, "派生图丢失了原图的透明区域"

        assert image.headers["etag"] == f'"{content_hash}"'
        assert content_hash == "sha256:" + hashlib.sha256(image.content).hexdigest()
        assert covers[0]["bytes"] == len(image.content)
        cached = client.get("/v1/covers/default", headers={**AUTH, "If-None-Match": f'"{content_hash}"'})
        assert cached.status_code == 304
        assert cached.content == b""

        # 分配表本身也带 ETag，未变化时 304。
        list_etag = client.get("/v1/covers", headers=AUTH).headers["etag"]
        assert client.get("/v1/covers", headers={**AUTH, "If-None-Match": list_etag}).status_code == 304

        # 替换原图后巡检：派生新文件、删除旧文件，contentHash 与 coverVersion 都变。
        original.write_bytes(synthetic_cover(seed=7))
        runtime.inspect()
        second_files = _derived(settings)
        assert len(second_files) == 1
        assert second_files != first_files
        assert not first_files[0].exists()
        assert runtime.covers.encodes == 2
        replaced = _covers(client)
        new_hash = replaced["covers"][0]["contentHash"]
        assert new_hash != content_hash
        assert replaced["coverVersion"] != cover_version
        stale = client.get("/v1/covers/default", headers={**AUTH, "If-None-Match": f'"{content_hash}"'})
        assert stale.status_code == 200
        assert stale.headers["etag"] == f'"{new_hash}"'
        replaced_version = replaced["coverVersion"]

        # 不存在或不合约束的 coverId 一律 404；缺少或错误的令牌 401。
        assert client.get("/v1/covers/nope", headers=AUTH).status_code == 404
        assert client.get("/v1/covers/Default.png", headers=AUTH).status_code == 404
        assert client.get("/v1/covers/default").status_code == 401
        assert client.get("/v1/covers").status_code == 401
        wrong = {"Authorization": "Bearer wrong-token"}
        assert client.get("/v1/covers/default", headers=wrong).status_code == 401

    # 重启不重新编码，coverVersion 与派生文件保持不变。
    with TestClient(create_app(settings)) as client:
        runtime = runtime_of(client)
        assert runtime.covers.encodes == 0
        assert _covers(client)["coverVersion"] == replaced_version
        assert _derived(settings) == second_files

        # 原图被替换为 LFS 指针文本：健康检查报告原因，该图不再下发，旧派生文件被清理。
        original.write_bytes(LFS_POINTER)
        runtime.inspect()
        health = client.get("/v1/health", headers=AUTH).json()
        assert health["status"] == "DEGRADED"
        problems = {p["file"]: p["reason"] for p in health["detail"]["coverProblems"]}
        assert "LFS" in problems["default.png"]
        assert _covers(client)["covers"] == []
        assert client.get("/v1/covers/default", headers=AUTH).status_code == 404
        assert _derived(settings) == []
        # 未鉴权的探测只拿到状态与版本，不暴露文件问题清单。
        assert set(client.get("/v1/health").json()) == {"status", "version"}

    # 原图目录可由环境变量改写（技术方案 3.11）。
    custom = tmp_path / "custom-covers"
    monkeypatch.setenv("LINGLING_COVER_DIR", str(custom))
    assert Settings.from_env().cover_dir == custom.resolve()

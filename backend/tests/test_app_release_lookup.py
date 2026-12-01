"""旧版客户端通过后端发现 GitHub 上已发布的 APK。"""

from pathlib import Path
from typing import Any

import httpx
from conftest import AUTH, make_settings
from fastapi.testclient import TestClient

from app.api import app_version
from app.main import create_app

REPO = "lizhedm/HERAPP"
VERSION = "0.1.11+13"
ASSET = "https://github.com/lizhedm/HERAPP/releases/download/v0.1.11/app-release.apk"


def _feed(version: str = VERSION) -> str:
    tag = version.split("+")[0]
    return f"""<feed xmlns="http://www.w3.org/2005/Atom"><entry>
      <link rel="alternate" href="https://github.com/{REPO}/releases/tag/v{tag}"/>
      <title>LingLing {version}</title>
      <content type="html">&lt;p&gt;本次更新说明&lt;/p&gt;
        &lt;p&gt;APK-Size-Bytes: 60181531&lt;/p&gt;</content>
    </entry></feed>"""


def _github(monkeypatch: Any, *, asset_status: int = 302) -> list[str]:
    calls: list[str] = []

    def github_get(url: str, **kwargs: Any) -> httpx.Response:
        calls.append(url)
        assert url == f"https://github.com/{REPO}/releases.atom"
        return httpx.Response(200, text=_feed(), request=httpx.Request("GET", url))

    def github_head(url: str, **kwargs: Any) -> httpx.Response:
        calls.append(url)
        if url.endswith("/releases/latest/download/app-release.apk"):
            return httpx.Response(302, headers={"Location": ASSET}, request=httpx.Request("HEAD", url))
        assert url == ASSET
        return httpx.Response(
            asset_status,
            headers={"Location": "https://release-assets.githubusercontent.com/file"}
            if asset_status == 302
            else {},
            request=httpx.Request("HEAD", url),
        )

    monkeypatch.setattr(httpx, "get", github_get)
    monkeypatch.setattr(httpx, "head", github_head)
    monkeypatch.setattr(app_version, "_release_cache", {})
    return calls


def test_latest_github_apk_reaches_old_client(tmp_path: Path, monkeypatch: Any) -> None:
    settings = make_settings(
        tmp_path,
        app_release_repo=REPO,
        app_version="0.1.10+12",
        app_download_url="https://github.com/lizhedm/HERAPP/releases/download/v0.1.10/app-release.apk",
    )
    calls = _github(monkeypatch)
    with TestClient(create_app(settings)) as client:
        for _ in range(2):
            response = client.get("/v1/app-version", headers=AUTH)
            assert response.status_code == 200
            assert response.json() == {
                "version": VERSION,
                "downloadUrl": ASSET,
                "sizeBytes": 60181531,
                "releaseNotes": "本次更新说明",
            }
    assert len(calls) == 3


def test_github_failure_keeps_configured_release(tmp_path: Path, monkeypatch: Any) -> None:
    settings = make_settings(
        tmp_path,
        app_release_repo=REPO,
        app_version="0.1.10+12",
        app_download_url="https://github.com/lizhedm/HERAPP/releases/download/v0.1.10/app-release.apk",
    )

    def github_head(url: str, **kwargs: Any) -> httpx.Response:
        raise httpx.ConnectError("offline")

    monkeypatch.setattr(httpx, "head", github_head)
    monkeypatch.setattr(app_version, "_release_cache", {})
    with TestClient(create_app(settings)) as client:
        response = client.get("/v1/app-version", headers=AUTH)
    assert response.status_code == 200
    assert response.json()["version"] == "0.1.10+12"


def test_incomplete_github_release_is_not_offered(tmp_path: Path, monkeypatch: Any) -> None:
    settings = make_settings(tmp_path, app_release_repo=REPO)
    _github(monkeypatch, asset_status=404)
    with TestClient(create_app(settings)) as client:
        response = client.get("/v1/app-version", headers=AUTH)
    assert response.status_code == 404


def test_configured_newer_version_wins_during_feed_delay(tmp_path: Path, monkeypatch: Any) -> None:
    settings = make_settings(
        tmp_path,
        app_release_repo=REPO,
        app_version="0.1.12+14",
        app_download_url="https://github.com/lizhedm/HERAPP/releases/download/v0.1.12/app-release.apk",
    )
    _github(monkeypatch)
    with TestClient(create_app(settings)) as client:
        response = client.get("/v1/app-version", headers=AUTH)
    assert response.status_code == 200
    assert response.json()["version"] == "0.1.12+14"

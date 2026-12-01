"""向已安装的客户端提供最新正式 Android 发布包。"""

import logging
import re
import threading
import time
import xml.etree.ElementTree as ET
from html.parser import HTMLParser
from urllib.parse import urlparse

import httpx
from fastapi import APIRouter, HTTPException

from app.api.deps import RuntimeDep
from app.api.schemas import AppVersion

router = APIRouter(prefix="/v1", tags=["app-version"])
log = logging.getLogger(__name__)
_repo_pattern = re.compile(r"[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+\Z")
_version_pattern = re.compile(r"\b(\d+\.\d+\.\d+\+\d+)\b")
_release_cache: dict[str, tuple[float, AppVersion | None]] = {}
_cache_lock = threading.Lock()


class _NotesParser(HTMLParser):
    def __init__(self) -> None:
        super().__init__()
        self.parts: list[str] = []

    def handle_data(self, data: str) -> None:
        self.parts.append(data)

    def handle_endtag(self, tag: str) -> None:
        if tag in {"p", "li", "div", "br"}:
            self.parts.append("\n")


def _parse_release_feed(feed: str, repo: str, tag: str, asset_url: str) -> AppVersion | None:
    namespace = "{http://www.w3.org/2005/Atom}"
    root = ET.fromstring(feed)
    release_url = f"https://github.com/{repo}/releases/tag/{tag}"
    for entry in root.findall(f"{namespace}entry"):
        link = entry.find(f"{namespace}link[@rel='alternate']")
        if link is None or link.get("href") != release_url:
            continue
        title = entry.findtext(f"{namespace}title", default="")
        match = _version_pattern.search(title)
        if match is None or tag != f"v{match.group(1).split('+')[0]}":
            return None
        parser = _NotesParser()
        parser.feed(entry.findtext(f"{namespace}content", default=""))
        lines = [line.strip() for line in "".join(parser.parts).splitlines() if line.strip()]
        size = 0
        notes: list[str] = []
        for line in lines:
            size_line = re.fullmatch(r"APK-Size-Bytes:\s*(\d+)", line)
            if size_line is not None:
                size = int(size_line.group(1))
            else:
                notes.append(line)
        return AppVersion(
            version=match.group(1),
            download_url=asset_url,
            size_bytes=size,
            release_notes="\n".join(notes),
        )
    return None


def _github_release(repo: str) -> AppVersion | None:
    if not _repo_pattern.fullmatch(repo):
        log.warning("Invalid app release repository: %s", repo)
        return None
    with _cache_lock:
        now = time.monotonic()
        cached = _release_cache.get(repo)
        if cached is not None and now < cached[0]:
            return cached[1]
        try:
            latest = httpx.head(
                f"https://github.com/{repo}/releases/latest/download/app-release.apk",
                timeout=5,
                follow_redirects=False,
            )
            asset_url = latest.headers.get("location", "")
            path = re.fullmatch(
                rf"https://github\.com/{re.escape(repo)}/releases/download/(v\d+\.\d+\.\d+)/app-release\.apk",
                asset_url,
            )
            if latest.status_code != 302 or path is None:
                raise ValueError("Latest release has no Android APK")
            asset = httpx.head(asset_url, timeout=5, follow_redirects=False)
            destination = urlparse(asset.headers.get("location", ""))
            if (
                asset.status_code != 302
                or destination.scheme != "https"
                or not destination.hostname
                or not destination.hostname.endswith(".githubusercontent.com")
            ):
                raise ValueError("Latest Android APK is unavailable")
            feed = httpx.get(f"https://github.com/{repo}/releases.atom", timeout=5)
            feed.raise_for_status()
            release = _parse_release_feed(feed.text, repo, path.group(1), asset_url)
        except (httpx.HTTPError, ET.ParseError, ValueError):
            log.warning("GitHub release lookup failed; using configured version", exc_info=True)
            release = None
        if release is None and cached is not None and cached[1] is not None:
            release = cached[1]
        _release_cache[repo] = (now + (300 if release is not None else 30), release)
        return release


def _version_key(version: str) -> tuple[int, int, int, int]:
    parts = re.fullmatch(r"(\d+)\.(\d+)\.(\d+)\+(\d+)", version)
    if parts is None:
        return (0, 0, 0, 0)
    return (int(parts[1]), int(parts[2]), int(parts[3]), int(parts[4]))


@router.get(
    "/app-version",
    response_model=AppVersion,
    name="getAppVersion",
    responses={404: {"description": "应用发布信息尚未配置"}},
)
def get_app_version(runtime: RuntimeDep) -> AppVersion:
    settings = runtime.settings
    fallback = (
        AppVersion(
            version=settings.app_version,
            download_url=settings.app_download_url,
            size_bytes=settings.app_size_bytes,
            release_notes=settings.app_release_notes,
        )
        if settings.app_version and settings.app_download_url
        else None
    )
    if settings.app_release_repo:
        release = _github_release(settings.app_release_repo)
        if release is not None and (
            fallback is None or _version_key(release.version) >= _version_key(fallback.version)
        ):
            return release
    if fallback is None:
        raise HTTPException(404, "APP_VERSION_NOT_CONFIGURED")
    return fallback

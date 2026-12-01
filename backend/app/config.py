"""后端运行设置，全部取自环境变量。

目录类设置给出仓库内的默认值，使克隆后直接 `uvicorn app.main:app` 即可在本机跑起来；
生产实例由 launchd plist 设置环境变量指向 `~/LingLing/` 下的目录（技术方案 2.1）。

访问令牌没有默认值。未设置时全部业务接口返回 401，只有 `/v1/health` 可达，
使漏配令牌的实例不会对内网敞开聊天数据。
"""

from __future__ import annotations

import os
from dataclasses import dataclass, field
from pathlib import Path

BACKEND_DIR = Path(__file__).resolve().parent.parent
DEFAULT_AI_BASE_URL = "https://api.deepseek.com"

# 本机调试 Flutter Web 时开发服务器端口随机，按主机名放行回环地址。
DEFAULT_CORS_ORIGIN_REGEX = r"^https?://(localhost|127\.0\.0\.1|\[::1\])(:\d+)?$"


def _path(name: str, default: Path) -> Path:
    raw = os.environ.get(name, "").strip()
    return Path(raw).expanduser().resolve() if raw else default


def _int(name: str, default: int, low: int, high: int) -> int:
    """越界或无法解析时回落默认值，与配置清单「越界取默认」的口径一致。"""
    raw = os.environ.get(name, "").strip()
    if not raw:
        return default
    try:
        value = int(raw)
    except ValueError:
        return default
    return value if low <= value <= high else default


def _tokens() -> tuple[str, ...]:
    # 逗号分隔多个值，支撑技术方案 9.2 的轮换宽限期：新旧令牌在窗口内同时有效。
    raw = os.environ.get("LINGLING_TOKEN", "")
    return tuple(t.strip() for t in raw.split(",") if t.strip())


@dataclass(frozen=True)
class Settings:
    data_dir: Path
    days_dir: Path
    cover_dir: Path
    tokens: tuple[str, ...]
    timezone: str
    prompt_version: str
    max_dates_per_sync: int
    cors_origin_regex: str
    cors_origins: tuple[str, ...] = field(default_factory=tuple)
    ai_base_url: str = DEFAULT_AI_BASE_URL
    ai_model: str = "deepseek-flash"
    ai_api_key: str = ""
    ai_concurrency: int = 3
    ai_max_dates_per_sync: int = 300
    ai_retry_count: int = 2
    importer_export_dir: Path = field(default_factory=lambda: Path.home() / "LingLing" / "export")
    importer_compensation_days: int = 7
    image_thumb_edge_pixels: int = 320
    image_unreferenced_retention_days: int = 7
    image_max_bytes: int = 2 * 1024 * 1024
    gate_hash_algo: str = "argon2id"
    gate_password: str = "QWEasdZXC@2026"
    gate_ta_password: str = "960928"
    content_gate_password: str = "QWEasdZXC@2026"
    app_version: str = ""
    app_download_url: str = ""
    app_size_bytes: int = 0
    app_release_notes: str = ""
    app_release_repo: str = ""

    @property
    def db_path(self) -> Path:
        return self.data_dir / "db" / "lingling.sqlite3"

    @property
    def cover_cache_dir(self) -> Path:
        return self.data_dir / "covers"

    @classmethod
    def from_env(cls) -> Settings:
        origins = tuple(
            o.strip() for o in os.environ.get("LINGLING_CORS_ORIGINS", "").split(",") if o.strip()
        )
        return cls(
            data_dir=_path("LINGLING_DATA_DIR", BACKEND_DIR / "data"),
            days_dir=_path("LINGLING_DAYS_DIR", BACKEND_DIR / "chatfiles"),
            cover_dir=_path("LINGLING_COVER_DIR", BACKEND_DIR / "images"),
            tokens=_tokens(),
            timezone=(
                os.environ.get("LINGLING_IMPORTER_TIMEZONE", "").strip()
                or os.environ.get("LINGLING_TIMEZONE", "").strip()
                or "Asia/Shanghai"
            ),
            prompt_version=os.environ.get("LINGLING_PROMPT_VERSION", "").strip() or "v3",
            max_dates_per_sync=_int(
                "LINGLING_MAX_DATES_PER_SYNC",
                _int("LINGLING_AI_MAX_DATES_PER_SYNC", 300, 1, 1000),
                1,
                1000,
            ),
            cors_origin_regex=os.environ.get("LINGLING_CORS_ORIGIN_REGEX", "").strip()
            or DEFAULT_CORS_ORIGIN_REGEX,
            cors_origins=origins,
            ai_base_url=os.environ.get("LINGLING_AI_BASE_URL", "").strip() or DEFAULT_AI_BASE_URL,
            ai_model=os.environ.get("LINGLING_AI_MODEL", "").strip() or "deepseek-flash",
            ai_api_key=os.environ.get("LINGLING_AI_API_KEY", "").strip(),
            ai_concurrency=_int("LINGLING_AI_CONCURRENCY", 3, 1, 5),
            ai_max_dates_per_sync=_int("LINGLING_AI_MAX_DATES_PER_SYNC", 300, 1, 1000),
            ai_retry_count=_int("LINGLING_AI_RETRY_COUNT", 2, 0, 5),
            importer_export_dir=_path("LINGLING_IMPORTER_EXPORT_DIR", BACKEND_DIR / "chatfiles"),
            importer_compensation_days=_int("LINGLING_IMPORTER_COMPENSATION_DAYS", 7, 1, 30),
            image_thumb_edge_pixels=_int("LINGLING_IMAGE_THUMB_EDGE_PIXELS", 320, 96, 1024),
            image_unreferenced_retention_days=_int("LINGLING_IMAGE_UNREFERENCED_RETENTION_DAYS", 7, 1, 90),
            image_max_bytes=_int("LINGLING_IMAGE_MAX_BYTES", 2 * 1024 * 1024, 262144, 10 * 1024 * 1024),
            gate_hash_algo="argon2id",
            gate_password=os.environ.get("LINGLING_GATE_PASSWORD", "920921"),
            gate_ta_password=os.environ.get("LINGLING_GATE_TA_PASSWORD", "960928"),
            content_gate_password=os.environ.get("LINGLING_CONTENT_GATE_PASSWORD", "QWEasdZXC@2026"),
            app_version=os.environ.get("LINGLING_APP_VERSION", "").strip(),
            app_download_url=os.environ.get("LINGLING_APP_DOWNLOAD_URL", "").strip(),
            app_size_bytes=_int("LINGLING_APP_SIZE_BYTES", 0, 0, 1000000000),
            app_release_notes=os.environ.get("LINGLING_APP_RELEASE_NOTES", "").strip(),
            app_release_repo=os.environ.get("LINGLING_APP_RELEASE_REPO", "").strip(),
        )

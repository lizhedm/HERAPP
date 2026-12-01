"""封面原图到 WebP 的派生与缓存（技术方案 3.11、10.3、10.4）。

派生只在两处发生：后端启动时与每日巡检时，均通过 `CoverLibrary.sync()`。
请求路径只读已派生的文件，不做编码，因此首个同步请求不承担编码耗时。

派生文件以原图 SHA-256 加派生参数命名，已存在即跳过：重启不重新编码，
改动下方两个常量会换一组文件名，从而在下一次启动时整批重新派生。
"""

from __future__ import annotations

import hashlib
import io
import logging
import os
import re
import threading
from dataclasses import dataclass, field
from pathlib import Path

from PIL import Image, UnidentifiedImageError

from app.covers.assign import DEFAULT_COVER_ID, RULE_VERSION

log = logging.getLogger(__name__)

# 两项改动会改变全部 contentHash，随代码评审发布，不进入配置文件（技术方案 3.11）。
MAX_EDGE_PIXELS = 1080
WEBP_QUALITY = 85

PARAMS_TAG = f"e{MAX_EDGE_PIXELS}q{WEBP_QUALITY}"
COVER_ID_RE = re.compile(r"^[a-z0-9-]+$")
DERIVED_NAME_RE = re.compile(r"^[0-9a-f]{64}\.e\d+q\d+\.webp$")
LFS_POINTER_PREFIX = b"version https://git-lfs"
HASH_PREFIX = "sha256:"


@dataclass(frozen=True)
class CoverAsset:
    cover_id: str
    source_hash: str
    path: Path
    content_hash: str
    bytes: int
    width: int
    height: int


@dataclass(frozen=True)
class CoverState:
    assets: dict[str, CoverAsset] = field(default_factory=dict)
    problems: dict[str, str] = field(default_factory=dict)
    cover_version: str = ""


def content_hash_of(data: bytes) -> str:
    return HASH_PREFIX + hashlib.sha256(data).hexdigest()


def cover_version_of(source_hashes: dict[str, str]) -> str:
    """分配规则版本号与全部原图哈希共同决定封面资源版本（技术方案 3.11）。"""
    material = f"rule={RULE_VERSION};" + ";".join(f"{k}={v}" for k, v in sorted(source_hashes.items()))
    return "c-" + hashlib.sha256(material.encode("utf-8")).hexdigest()[:8]


def encode_webp(source: bytes) -> tuple[bytes, int, int]:
    """解码原图并编码为 WebP，长边超过上限时等比缩小，不放大，保留 alpha。"""
    with Image.open(io.BytesIO(source)) as opened:
        opened.load()
        has_alpha = opened.mode in ("RGBA", "LA", "PA") or "transparency" in opened.info
        image = opened.convert("RGBA" if has_alpha else "RGB")
    width, height = image.size
    longest = max(width, height)
    if longest > MAX_EDGE_PIXELS:
        scale = MAX_EDGE_PIXELS / longest
        size = (max(1, round(width * scale)), max(1, round(height * scale)))
        image = image.resize(size, Image.Resampling.LANCZOS)
    buffer = io.BytesIO()
    image.save(buffer, format="WEBP", quality=WEBP_QUALITY, method=6)
    return buffer.getvalue(), image.size[0], image.size[1]


def _read_size(path: Path) -> tuple[int, int]:
    with Image.open(path) as image:
        return image.size


class CoverLibrary:
    def __init__(self, source_dir: Path, cache_dir: Path) -> None:
        self.source_dir = source_dir
        self.cache_dir = cache_dir
        self.encodes = 0
        self._state = CoverState(cover_version=cover_version_of({}))
        self._lock = threading.Lock()

    @property
    def state(self) -> CoverState:
        return self._state

    def get(self, cover_id: str) -> CoverAsset | None:
        return self._state.assets.get(cover_id)

    def sync(self) -> CoverState:
        """派生缺失的文件，删除不再被引用的旧文件，刷新 coverVersion。可重复执行。"""
        with self._lock:
            self.cache_dir.mkdir(parents=True, exist_ok=True)
            assets: dict[str, CoverAsset] = {}
            problems: dict[str, str] = {}
            source_hashes: dict[str, str] = {}
            sources = sorted(self.source_dir.glob("*.png")) if self.source_dir.is_dir() else []
            for source in sources:
                cover_id = source.stem
                if not COVER_ID_RE.match(cover_id):
                    problems[source.name] = "文件名不符合 coverId 约束：小写字母、数字与连字符"
                    continue
                try:
                    raw = source.read_bytes()
                except OSError as exc:
                    problems[source.name] = f"无法读取: {exc}"
                    continue
                if raw.startswith(LFS_POINTER_PREFIX):
                    problems[source.name] = "原图是 Git LFS 指针文本，执行 git lfs pull 取回原图"
                    continue
                source_hash = hashlib.sha256(raw).hexdigest()
                try:
                    assets[cover_id] = self._derive(cover_id, source_hash, raw)
                except (UnidentifiedImageError, OSError, ValueError) as exc:
                    problems[source.name] = f"原图不可解码: {exc}"
                    continue
                source_hashes[cover_id] = source_hash
            if DEFAULT_COVER_ID not in assets and f"{DEFAULT_COVER_ID}.png" not in problems:
                problems[f"{DEFAULT_COVER_ID}.png"] = "默认封面原图不存在"
            self._prune({a.path.name for a in assets.values()})
            self._state = CoverState(
                assets=assets, problems=problems, cover_version=cover_version_of(source_hashes)
            )
            for name, reason in problems.items():
                log.warning("封面原图 %s: %s", name, reason)
            return self._state

    def _derive(self, cover_id: str, source_hash: str, raw: bytes) -> CoverAsset:
        target = self.cache_dir / f"{source_hash}.{PARAMS_TAG}.webp"
        if target.exists():
            data = target.read_bytes()
            width, height = _read_size(target)
        else:
            data, width, height = encode_webp(raw)
            self.encodes += 1
            temp = target.with_suffix(".tmp")
            temp.write_bytes(data)
            os.replace(temp, target)
            log.info("派生封面 %s → %s（%d×%d，%d 字节）", cover_id, target.name, width, height, len(data))
        return CoverAsset(
            cover_id=cover_id,
            source_hash=source_hash,
            path=target,
            content_hash=content_hash_of(data),
            bytes=len(data),
            width=width,
            height=height,
        )

    def _prune(self, keep: set[str]) -> None:
        for path in self.cache_dir.iterdir():
            if path.name in keep:
                continue
            if DERIVED_NAME_RE.match(path.name) or path.suffix == ".tmp":
                try:
                    path.unlink()
                    log.info("删除不再引用的封面派生文件 %s", path.name)
                except OSError as exc:
                    log.warning("删除封面派生文件 %s 失败: %s", path.name, exc)

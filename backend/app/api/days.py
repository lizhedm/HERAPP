"""日清单与日文件（需求 3.9、技术方案 3.2）。"""

from __future__ import annotations

import hashlib
from typing import Annotated

from fastapi import APIRouter, Header, HTTPException, Response, status

from app.api.deps import RuntimeDep, etag_matches, not_modified, quote_etag
from app.api.schemas import Manifest, ManifestDay
from app.store.dayfiles import is_valid_date

router = APIRouter(prefix="/v1", tags=["days"])

# 日文件与清单都可能在导出管线写入后变化，客户端每次都带 If-None-Match 重新验证。
REVALIDATE = {"Cache-Control": "no-cache"}

IfNoneMatch = Annotated[str | None, Header(alias="If-None-Match")]


@router.get(
    "/manifest",
    response_model=Manifest,
    name="getManifest",
    responses={304: {"description": "清单未变化"}},
)
def get_manifest(
    runtime: RuntimeDep, response: Response, if_none_match: IfNoneMatch = None
) -> Response | Manifest:
    runtime.days.refresh()
    entries = runtime.days.entries()
    digest = hashlib.sha256("\n".join(f"{e.date}:{e.file_hash}" for e in entries).encode()).hexdigest()
    version = runtime.store.manifest_version(digest)
    today = runtime.today()
    # today 每天变化而 version 不变，因此 ETag 同时取两者，跨日后客户端拿到新的进行中日期。
    material = f"{digest};{today};{runtime.settings.timezone}"
    etag = "m-" + hashlib.sha256(material.encode()).hexdigest()[:16]
    if etag_matches(if_none_match, etag):
        return not_modified(etag, REVALIDATE)
    response.headers["ETag"] = quote_etag(etag)
    response.headers.update(REVALIDATE)
    return Manifest(
        version=version,
        timezone=runtime.settings.timezone,
        today=today,
        days=[
            ManifestDay(
                date=e.date,
                file=f"days/{e.date}.json",
                updated_at=e.updated_at,
                etag=e.file_hash,
                message_count=e.message_count,
                interaction=e.interaction,
            )
            for e in entries
        ],
    )


@router.get(
    "/days/{date}",
    name="getDayFile",
    response_class=Response,
    responses={
        200: {"description": "日文件 JSON，结构见需求 3.9", "content": {"application/json": {}}},
        304: {"description": "日文件未变化"},
        404: {"description": "该日期没有日文件"},
    },
)
def get_day_file(date: str, runtime: RuntimeDep, if_none_match: IfNoneMatch = None) -> Response:
    # 兼容清单 file 字段的写法 days/2026-11-13.json。
    date = date.removesuffix(".json")
    if not is_valid_date(date):
        raise HTTPException(status.HTTP_404_NOT_FOUND, "DAY_NOT_FOUND")
    entry = runtime.days.get(date)
    if entry is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "DAY_NOT_FOUND")
    try:
        stat = entry.path.stat()
        if (stat.st_mtime_ns, stat.st_size) != entry.stamp:
            # 索引之后文件被导出管线改写，重建条目使 ETag 与返回的字节一致。
            runtime.days.refresh()
            refreshed = runtime.days.get(date)
            if refreshed is None:
                raise HTTPException(status.HTTP_404_NOT_FOUND, "DAY_NOT_FOUND")
            entry = refreshed
        if etag_matches(if_none_match, entry.file_hash):
            return not_modified(entry.file_hash, REVALIDATE)
        body = entry.path.read_bytes()
    except FileNotFoundError as exc:
        runtime.days.refresh()
        raise HTTPException(status.HTTP_404_NOT_FOUND, "DAY_NOT_FOUND") from exc
    headers = {"ETag": quote_etag(entry.file_hash), **REVALIDATE}
    return Response(content=body, media_type="application/json", headers=headers)

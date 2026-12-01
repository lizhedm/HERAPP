"""封面分配表与封面图（需求 5.2、3.9，技术方案 3.11）。请求路径只读已派生的文件。"""

from __future__ import annotations

import hashlib
from typing import Annotated

from fastapi import APIRouter, Header, HTTPException, Query, Response, status
from fastapi.responses import FileResponse

from app.api.deps import RuntimeDep, check_range, etag_matches, not_modified, quote_etag
from app.api.schemas import CoverAssignment, CoverList
from app.covers.assign import assign
from app.covers.derive import COVER_ID_RE

router = APIRouter(prefix="/v1/covers", tags=["covers"])

IfNoneMatch = Annotated[str | None, Header(alias="If-None-Match")]
FromQuery = Annotated[str | None, Query(alias="from", description="起始日期（含）")]
ToQuery = Annotated[str | None, Query(alias="to", description="结束日期（含）")]

# 同一 contentHash 的字节永不改变，客户端缓存按哈希持久保存（技术方案 3.11）。
IMMUTABLE = {"Cache-Control": "public, max-age=31536000, immutable"}
REVALIDATE = {"Cache-Control": "no-cache"}


@router.get(
    "",
    response_model=CoverList,
    name="listCovers",
    responses={304: {"description": "分配表未变化"}},
)
def list_covers(
    runtime: RuntimeDep,
    response: Response,
    start: FromQuery = None,
    end: ToQuery = None,
    if_none_match: IfNoneMatch = None,
) -> Response | CoverList:
    check_range(start, end)
    runtime.days.refresh()
    state = runtime.covers.state
    covers: list[CoverAssignment] = []
    for entry in runtime.days.entries(start, end):
        # 零消息日期不分配封面，客户端展示空白卡（需求 4.6）。
        if entry.message_count == 0:
            continue
        cover_id = assign(entry.date, runtime.store.evaluation(entry.date))
        asset = state.assets.get(cover_id)
        if asset is None:
            # 原图缺失或不可解码：该日不下发，客户端展示占位块，原因见 /v1/health。
            continue
        covers.append(
            CoverAssignment(
                date=entry.date, cover_id=cover_id, content_hash=asset.content_hash, bytes=asset.bytes
            )
        )
    # coverVersion 只反映图集与规则，区间内日期集合变化也要让客户端重拉，因此 ETag 另算。
    material = state.cover_version + ";" + ";".join(f"{c.date}={c.content_hash}" for c in covers)
    etag = "cv-" + hashlib.sha256(material.encode()).hexdigest()[:16]
    if etag_matches(if_none_match, etag):
        return not_modified(etag, REVALIDATE)
    response.headers["ETag"] = quote_etag(etag)
    response.headers.update(REVALIDATE)
    return CoverList(cover_version=state.cover_version, covers=covers)


@router.get(
    "/{cover_id}",
    name="getCoverImage",
    response_class=Response,
    responses={
        200: {"description": "封面 WebP 字节，ETag 取 contentHash", "content": {"image/webp": {}}},
        304: {"description": "客户端已有该 contentHash"},
        404: {"description": "coverId 不存在或原图不可解码"},
    },
)
def get_cover(cover_id: str, runtime: RuntimeDep, if_none_match: IfNoneMatch = None) -> Response:
    if not COVER_ID_RE.match(cover_id):
        raise HTTPException(status.HTTP_404_NOT_FOUND, "COVER_NOT_FOUND")
    asset = runtime.covers.get(cover_id)
    if asset is None or not asset.path.is_file():
        raise HTTPException(status.HTTP_404_NOT_FOUND, "COVER_NOT_FOUND")
    if etag_matches(if_none_match, asset.content_hash):
        return not_modified(asset.content_hash, IMMUTABLE)
    headers = {"ETag": quote_etag(asset.content_hash), **IMMUTABLE}
    return FileResponse(asset.path, media_type="image/webp", headers=headers)

from __future__ import annotations

import hashlib
import io
import time
import uuid
from pathlib import Path
from typing import Annotated, cast

from fastapi import APIRouter, File, Form, Header, HTTPException, Query, UploadFile, status
from fastapi.responses import Response
from PIL import Image

from app.api.deps import RuntimeDep, etag_matches, not_modified, quote_etag
from app.api.schemas import ImageRefResponse, ImageUploadResponse
from app.runtime import Runtime

router = APIRouter(prefix="/v1/images", tags=["images"])


def _number(value: object) -> int:
    return int(cast(int | str, value))


def _paths(runtime: Runtime, content_hash: str) -> tuple[Path, Path]:
    root = runtime.settings.data_dir / "images"
    directory = root / content_hash[:2] / content_hash[2:4]
    return directory / content_hash, directory / f"{content_hash}_thumb"


@router.post(
    "",
    response_model=ImageUploadResponse,
    name="uploadImage",
    responses={413: {"description": "图片超过大小上限"}},
)
async def upload_image(
    runtime: RuntimeDep,
    file: Annotated[UploadFile, File(...)],
    idempotency_key: Annotated[
        str | None, Form(alias="idempotencyKey", description="条目标识:上传文件的 SHA-256")
    ] = None,
    item_id: Annotated[str | None, Form(alias="itemId")] = None,
) -> ImageUploadResponse:
    limit = runtime.settings.image_max_bytes
    raw = await file.read(limit + 1)
    if len(raw) > limit:
        raise HTTPException(status.HTTP_413_CONTENT_TOO_LARGE, "IMAGE_TOO_LARGE")
    if not raw:
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_ENTITY, "EMPTY_IMAGE")
    content_hash = hashlib.sha256(raw).hexdigest()
    if idempotency_key is not None:
        key_item, _, key_hash = idempotency_key.rpartition(":")
        if not key_item or key_hash.lower() != content_hash or (item_id and item_id != key_item):
            raise HTTPException(status.HTTP_422_UNPROCESSABLE_ENTITY, "INVALID_IDEMPOTENCY_KEY")
        item_id = key_item
    existing = runtime.store.image_by_hash(content_hash)
    image_id: str
    if existing is not None:
        image_id = str(existing["image_id"])
        if item_id:
            runtime.store.replace_image_ref(item_id, image_id, int(time.time() * 1000))
        return ImageUploadResponse(
            image_id=image_id,
            content_hash=content_hash,
            width=_number(existing["width"]),
            height=_number(existing["height"]),
            bytes=_number(existing["bytes"]),
        )
    try:
        image = Image.open(io.BytesIO(raw))
        image.load()
        width, height = image.size
        # 统一存为 JPEG，避免外部文件类型影响下载与缩略图生成。
        converted = image.convert("RGB")
        original = io.BytesIO()
        converted.save(original, format="JPEG", quality=90, optimize=True)
        payload = raw if image.format == "JPEG" else original.getvalue()
        content_hash = hashlib.sha256(payload).hexdigest()
        existing = runtime.store.image_by_hash(content_hash)
        if existing is not None:
            image_id = str(existing["image_id"])
            if item_id:
                runtime.store.replace_image_ref(item_id, image_id, int(time.time() * 1000))
            return ImageUploadResponse(
                image_id=image_id,
                content_hash=content_hash,
                width=_number(existing["width"]),
                height=_number(existing["height"]),
                bytes=_number(existing["bytes"]),
            )
        if len(payload) > limit:
            raise HTTPException(status.HTTP_413_CONTENT_TOO_LARGE, "IMAGE_TOO_LARGE")
        image_id = uuid.uuid4().hex
        path, thumb = _paths(runtime, content_hash)
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(payload)
        converted.thumbnail(
            (runtime.settings.image_thumb_edge_pixels, runtime.settings.image_thumb_edge_pixels)
        )
        converted.save(thumb, format="JPEG", quality=75, optimize=True)
        runtime.store.insert_image(
            image_id, content_hash, len(payload), width, height, int(time.time() * 1000)
        )
        if item_id:
            runtime.store.replace_image_ref(item_id, image_id, int(time.time() * 1000))
    except HTTPException:
        raise
    except Exception as exc:
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_ENTITY, "INVALID_IMAGE") from exc
    return ImageUploadResponse(
        image_id=image_id, content_hash=content_hash, width=width, height=height, bytes=len(payload)
    )


@router.get(
    "/{image_id}",
    name="getImage",
    responses={404: {"description": "图片不存在"}, 304: {"description": "图片未变化"}},
)
def get_image(
    runtime: RuntimeDep,
    image_id: str,
    variant: str = Query(default="original"),
    if_none_match: str | None = Header(default=None, alias="If-None-Match"),
) -> Response:
    row = runtime.store.image(image_id)
    if row is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "IMAGE_NOT_FOUND")
    content_hash = str(row["content_hash"])
    original, thumb = _paths(runtime, content_hash)
    path = thumb if variant == "thumb" else original
    if not path.is_file():
        raise HTTPException(status.HTTP_404_NOT_FOUND, "IMAGE_NOT_FOUND")
    if etag_matches(if_none_match, content_hash):
        return not_modified(content_hash, {"Cache-Control": "public, max-age=31536000, immutable"})
    return Response(
        path.read_bytes(),
        media_type="image/jpeg",
        headers={"ETag": quote_etag(content_hash), "Cache-Control": "public, max-age=31536000, immutable"},
    )


@router.post(
    "/{image_id}/refs/{item_id}", name="addImageReference", responses={404: {"description": "图片不存在"}}
)
def add_image_reference(runtime: RuntimeDep, image_id: str, item_id: str) -> ImageRefResponse:
    if runtime.store.image(image_id) is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "IMAGE_NOT_FOUND")
    return ImageRefResponse(added=runtime.store.add_image_ref(item_id, image_id, int(time.time() * 1000)))


@router.delete(
    "/{image_id}/refs/{item_id}", name="removeImageReference", responses={404: {"description": "图片不存在"}}
)
def remove_image_reference(runtime: RuntimeDep, image_id: str, item_id: str) -> ImageRefResponse:
    return ImageRefResponse(
        removed=runtime.store.remove_image_ref(item_id, image_id, int(time.time() * 1000))
    )

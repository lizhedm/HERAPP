"""6 类用户资产的增量拉取与回写（需求 3.8，技术方案 3.2、4.3）。"""

from __future__ import annotations

import json
from typing import Annotated, Any

from fastapi import APIRouter, Body, Header, HTTPException, Query
from dataclasses import replace

from app.api.deps import RuntimeDep
from app.api.schemas import UserRecordIn, UserRecordOut, UserRecordPage, UserWriteResponse, UserWriteResult
from app.store.db import UserRecord
from app.userdata.arbiter import WriteBackEntity

router = APIRouter(prefix="/v1/userdata", tags=["userdata"])

# 单次提交条数上限，与客户端回写队列的批量一致，避免一次请求持锁过久。
MAX_BATCH = 200
PRIVATE_ENTITIES = {"PREFERENCE_ITEM", "PREFERENCE_CATEGORY_CUSTOM", "GIFT_ITEM"}


def _perspective(runtime: RuntimeDep, session: str | None) -> str:
    if session is None:
        return "me"  # Existing clients and records belong to the original perspective.
    value = runtime.gate_sessions.get(session)
    if value is None:
        raise HTTPException(401, "INVALID_GATE_SESSION")
    return value


def _visible(record: UserRecord, perspective: str) -> UserRecord | None:
    if record.entity not in PRIVATE_ENTITIES:
        return record
    if perspective == "ta":
        return replace(record, entity_key=record.entity_key[3:]) if record.entity_key.startswith("ta:") else None
    return None if record.entity_key.startswith("ta:") else record


def canonical(payload: dict[str, Any]) -> str:
    """规范化序列化：同一内容得到同一字符串，裁决的「同内容重试」判定依赖这一点。"""
    return json.dumps(payload, ensure_ascii=False, sort_keys=True, separators=(",", ":"))


def _out(record: UserRecord) -> UserRecordOut:
    payload: Any = json.loads(record.payload_json)
    return UserRecordOut(
        entity=WriteBackEntity(record.entity),
        entity_key=record.entity_key,
        payload=payload if isinstance(payload, dict) else {},
        updated_at=record.updated_at,
        seq=record.seq,
    )


@router.get("", response_model=UserRecordPage, name="listUserData")
def list_userdata(
    runtime: RuntimeDep, since: Annotated[int, Query(ge=0, description="上次拉取返回的 watermark")] = 0,
    x_gate_session: Annotated[str | None, Header(alias="X-Gate-Session")] = None,
) -> UserRecordPage:
    perspective = _perspective(runtime, x_gate_session)
    records = [visible for record in runtime.store.user_records_since(since)
               if (visible := _visible(record, perspective)) is not None]
    watermark = max((r.seq for r in records), default=since)
    return UserRecordPage(watermark=watermark, records=[_out(r) for r in records])


@router.post("", response_model=UserWriteResponse, name="writeUserData")
def write_userdata(
    runtime: RuntimeDep, changes: Annotated[list[UserRecordIn], Body(max_length=MAX_BATCH)],
    x_gate_session: Annotated[str | None, Header(alias="X-Gate-Session")] = None,
) -> UserWriteResponse:
    """逐条按 updatedAt 裁决，按提交顺序返回结果。同一请求内同一条目出现多次时按顺序依次裁决。"""
    results: list[UserWriteResult] = []
    perspective = _perspective(runtime, x_gate_session)
    for change in changes:
        key = f"ta:{change.entity_key}" if perspective == "ta" and change.entity.value in PRIVATE_ENTITIES else change.entity_key
        write = runtime.store.write_user_record(
            change.entity.value, key, canonical(change.payload), change.updated_at
        )
        results.append(
            UserWriteResult(
                entity=change.entity,
                entity_key=change.entity_key,
                verdict=write.verdict,
                record=_out(_visible(write.record, perspective) or write.record),
            )
        )
    return UserWriteResponse(results=results)

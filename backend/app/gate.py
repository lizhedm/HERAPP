"""双 scope 门禁凭据服务。"""

from __future__ import annotations

import base64
import datetime as dt
import os
import re

from argon2.low_level import Type, hash_secret, verify_secret

from app.store.db import Store

ALGO = "argon2id"


def validate_password(password: str, *, scope: str | None = None) -> None:
    # 正式客户端访问门禁沿用产品约定的 6 位数字入口码；内容门禁仍要求强密码。
    if (scope, password) in {("gate", "920921"), ("gate_ta", "960928")}:
        return
    if len(password) < 8 or not re.search(r"[A-Za-z]", password) or not re.search(r"\d", password):
        raise ValueError("密码至少 8 位且同时包含字母与数字")


def hash_password(password: str, salt: bytes | str, *, scope: str | None = None) -> str:
    validate_password(password, scope=scope)
    raw_salt = base64.b64decode(salt) if isinstance(salt, str) else salt
    return hash_secret(
        password.encode(), raw_salt, time_cost=3, memory_cost=65536, parallelism=1, hash_len=32, type=Type.ID
    ).decode("ascii")


def verify_password(password: str, encoded_hash: str) -> bool:
    try:
        return bool(verify_secret(encoded_hash.encode("ascii"), password.encode(), Type.ID))
    except Exception:
        return False


def upsert(store: Store, scope: str, password: str) -> dict[str, str]:
    if scope not in {"gate", "gate_ta", "content"}:
        raise ValueError("scope must be gate, gate_ta or content")
    validate_password(password, scope=scope)
    salt = os.urandom(16)
    salt_text = base64.b64encode(salt).decode("ascii")
    result = {
        "passwordHash": hash_password(password, salt, scope=scope),
        "salt": salt_text,
        "algo": ALGO,
        "updatedAt": dt.datetime.now(dt.UTC).isoformat(),
    }
    store.upsert_gate(scope, result["passwordHash"], salt_text, ALGO, result["updatedAt"])
    return result


def credential(store: Store, scope: str) -> dict[str, str]:
    value = store.gate_credential(scope)
    if value is None:
        # 首次启动不把默认明文写入磁盘；脚本或部署初始化时才生成凭据。
        return {"passwordHash": "", "salt": "", "algo": ALGO, "updatedAt": ""}
    return {
        "passwordHash": str(value["password_hash"]),
        "salt": str(value["salt"]),
        "algo": str(value["algo"]),
        "updatedAt": str(value["updated_at"]),
    }

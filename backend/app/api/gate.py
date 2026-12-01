from __future__ import annotations

from fastapi import APIRouter, Body, HTTPException
from typing import Annotated

from app.api.deps import RuntimeDep
from app.api.schemas import GateCredential
from app.gate import credential, verify_password

router = APIRouter(prefix="/v1", tags=["gate"])


@router.get("/gate", response_model=GateCredential, name="getGateCredential")
def get_gate(runtime: RuntimeDep) -> GateCredential:
    return GateCredential(**credential(runtime.store, "gate"))


@router.get("/content-gate", response_model=GateCredential, name="getContentGateCredential")
def get_content_gate(runtime: RuntimeDep) -> GateCredential:
    return GateCredential(**credential(runtime.store, "content"))


@router.get("/gate/ta", response_model=GateCredential, name="getTaGateCredential")
def get_ta_gate(runtime: RuntimeDep) -> GateCredential:
    return GateCredential(**credential(runtime.store, "gate_ta"))


@router.post("/gate/session", name="createGateSession")
def create_gate_session(runtime: RuntimeDep, body: Annotated[dict[str, str], Body()]) -> dict[str, str]:
    password = body.get("password", "")
    for scope, perspective in (("gate", "me"), ("gate_ta", "ta")):
        stored = runtime.store.gate_credential(scope)
        if stored is not None and verify_password(password, str(stored["password_hash"])):
            return {"perspective": perspective, "sessionToken": runtime.new_gate_session(perspective)}
    raise HTTPException(401, "INVALID_GATE_PASSWORD")

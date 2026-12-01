"""本文件由 tests/generate.py 从 tests/registry/ 生成，测试函数与用例 ID 一一对应。

用例的 given / when / then 见各函数注释，断言在此实现。
实现一条用例时删除该条的 skip 标记。
"""

from pathlib import Path
from typing import Any
from urllib.parse import quote

import yaml
from conftest import AUTH, chat, make_settings, runtime_of, synthetic_cover, write_day
from fastapi.testclient import TestClient
from httpx2 import Response
from jsonschema import Draft202012Validator
from referencing import Registry, Resource
from referencing.jsonschema import DRAFT202012

from app.main import create_app
from app.store.db import EvaluationRecord

CONTRACT = Path(__file__).resolve().parents[2] / "contracts" / "openapi.yaml"
SPEC_URI = "urn:lingling:openapi"
EXPORT_HINT = (
    "cd backend && uv run python -c 'import yaml,sys; from app.main import app; "
    "yaml.safe_dump(app.openapi(), sys.stdout, allow_unicode=True, sort_keys=True)' "
    "> ../contracts/openapi.yaml"
)


def _pointer(*segments: str) -> str:
    return "".join("/" + quote(s.replace("~", "~0").replace("/", "~1"), safe="") for s in segments)


class Contract:
    """按契约中的 JSON Schema 校验请求与响应，并记录覆盖到的操作。"""

    def __init__(self, spec: dict[str, Any]) -> None:
        self.spec = spec
        resource = Resource.from_contents(spec, default_specification=DRAFT202012)
        self.registry: Registry[Any] = Registry().with_resource(SPEC_URI, resource)
        self.covered: set[tuple[str, str]] = set()

    def _validator(self, pointer: str) -> Draft202012Validator:
        return Draft202012Validator({"$ref": f"{SPEC_URI}#{pointer}"}, registry=self.registry)

    def errors(self, pointer: str, instance: Any) -> list[str]:
        return [
            f"{'/'.join(map(str, e.absolute_path))}: {e.message}"
            for e in self._validator(pointer).iter_errors(instance)
        ]

    def response(self, path: str, method: str, response: Response) -> None:
        operation = self.spec["paths"][path][method]
        code = str(response.status_code)
        assert code in operation["responses"], f"{method.upper()} {path} 返回了契约未声明的 {code}"
        content = operation["responses"][code].get("content", {})
        # 日文件按原字节透传，契约只声明媒体类型，结构以需求 3.9 与导出管线的单测为准。
        if "schema" in content.get("application/json", {}) and response.content:
            pointer = _pointer(
                "paths", path, method, "responses", code, "content", "application/json", "schema"
            )
            problems = self.errors(pointer, response.json())
            assert not problems, f"{method.upper()} {path} {code} 响应不满足契约: {problems}"
        self.covered.add((method, path))

    def request(self, path: str, method: str, body: Any) -> list[str]:
        pointer = _pointer("paths", path, method, "requestBody", "content", "application/json", "schema")
        return self.errors(pointer, body)


def _seed(tmp_path: Path) -> Any:
    settings = make_settings(
        tmp_path,
        app_version="1.1.0+12",
        app_download_url="https://example.test/LingLing.dmg",
        app_size_bytes=60000000,
        app_release_notes="新增年月快速选择",
    )
    settings.cover_dir.mkdir(parents=True)
    (settings.cover_dir / "default.png").write_bytes(synthetic_cover())
    hashes = {d: write_day(settings.days_dir, d, chat()) for d in ("2026-10-01", "2026-10-02", "2026-10-03")}
    return settings, hashes


def test_sys_backend_014(tmp_path: Path) -> None:
    """双向契约一致"""
    # SYS-BACKEND-014 [P0] OpenAPI 契约与后端实现双向一致
    # 需求 REQ-16-01, REQ-16-03 / 章节 2.2
    # given: 后端 OpenAPI 文档与客户端生成的请求模型
    # when: 执行契约校验
    # then: 后端实际响应满足 OpenAPI 声明的结构与类型
    # then: 客户端请求满足 OpenAPI 声明的必填字段
    # then: 契约变更未同步时校验失败并阻断合并
    settings, hashes = _seed(tmp_path)
    app = create_app(settings)

    # 提交的契约与实现生成的一致，否则说明改了路由却未导出契约。
    assert CONTRACT.is_file(), f"契约文件缺失，执行导出：{EXPORT_HINT}"
    committed = yaml.safe_load(CONTRACT.read_text(encoding="utf-8"))
    generated = app.openapi()
    assert committed == generated, f"contracts/openapi.yaml 与实现不一致，重新导出：{EXPORT_HINT}"
    contract = Contract(committed)

    # 客户端回写与入队请求的形态，与 Dart 侧 SyncEngine 发送的一致。
    enqueue_body = {"dates": ["2026-10-01", "2026-10-02"], "force": False}
    userdata_body = [
        {
            "entity": "DAY_CARD_USER_DATA",
            "entityKey": "2026-10-01",
            "payload": {"summary": "去看了展", "favorite": True},
            "updatedAt": 1_760_000_000_000,
        }
    ]
    assert contract.request("/v1/evaluations/enqueue", "post", enqueue_body) == []
    assert contract.request("/v1/userdata", "post", userdata_body) == []
    # 缺必填字段的请求在契约层即不合格，服务端也以 422 拒绝，两侧口径一致。
    missing_key = [{k: v for k, v in userdata_body[0].items() if k != "entityKey"}]
    assert contract.request("/v1/userdata", "post", missing_key) != []
    assert contract.request("/v1/evaluations/enqueue", "post", {"force": True}) != []

    with TestClient(app) as client:
        store = runtime_of(client).store
        store.save_evaluation(
            EvaluationRecord(
                date="2026-10-01",
                status="SUCCESS",
                overall_score=88,
                emotion_type="SWEET",
                emotion_score=90,
                intimacy_score=86,
                summary="去看了展",
                highlights=["一起去看展"],
                fun_moments=["猫猫打哈欠"],
                prompt_version="v1",
                file_hash=hashes["2026-10-01"],
                eval_version=0,
                evaluated_at=None,
                fail_reason=None,
            )
        )

        def call(method: str, path: str, url: str | None = None, **kwargs: Any) -> Response:
            response = client.request(method.upper(), url or path, **kwargs)
            contract.response(path, method, response)
            return response

        call("get", "/v1/health")
        call("get", "/v1/health", headers=AUTH)
        assert call("get", "/v1/app-version", headers=AUTH).json() == {
            "version": "1.1.0+12",
            "downloadUrl": "https://example.test/LingLing.dmg",
            "sizeBytes": 60000000,
            "releaseNotes": "新增年月快速选择",
        }
        assert call("get", "/v1/app-version").status_code == 401
        manifest = call("get", "/v1/manifest", headers=AUTH)
        assert manifest.status_code == 200
        call("get", "/v1/manifest")
        call("get", "/v1/manifest", headers={**AUTH, "If-None-Match": manifest.headers["etag"]})
        call("get", "/v1/days/{date}", "/v1/days/2026-10-01", headers=AUTH)
        call("get", "/v1/days/{date}", "/v1/days/2026-10-09", headers=AUTH)
        call("get", "/v1/evaluations", params={"from": "2026-10-01", "to": "2026-10-31"}, headers=AUTH)
        call("get", "/v1/evaluations", params={"from": "2026-10-31", "to": "2026-10-01"}, headers=AUTH)
        assert call("post", "/v1/evaluations/enqueue", json=enqueue_body, headers=AUTH).status_code == 200
        assert call("post", "/v1/evaluations/enqueue", json={"force": True}, headers=AUTH).status_code == 422
        call("get", "/v1/evaluations/progress", headers=AUTH)
        assert store.claim_next() == ("2026-10-02", False)
        running = call("get", "/v1/evaluations", headers=AUTH).json()["evaluations"][-1]
        assert (running["date"], running["status"], running["evalVersion"]) == ("2026-10-02", "RUNNING", 0)
        store.enqueue(["2026-10-03"], front=False, force=False)
        assert call("post", "/v1/evaluations/cancel").status_code == 401
        assert call("post", "/v1/evaluations/cancel", headers=AUTH).json() == {"cancelled": 1}
        assert call("post", "/v1/evaluations/cancel", headers=AUTH).json() == {"cancelled": 0}
        assert store.queue_states(["2026-10-02", "2026-10-03"]) == {"2026-10-02": "running"}
        call("get", "/v1/covers", params={"from": "2026-10-01", "to": "2026-10-31"}, headers=AUTH)
        call("get", "/v1/covers/{cover_id}", "/v1/covers/default", headers=AUTH)
        call("get", "/v1/covers/{cover_id}", "/v1/covers/missing", headers=AUTH)
        assert call("post", "/v1/userdata", json=userdata_body, headers=AUTH).status_code == 200
        assert call("post", "/v1/userdata", json=missing_key, headers=AUTH).status_code == 422
        call("get", "/v1/userdata", params={"since": 0}, headers=AUTH)
        call("get", "/v1/gate", headers=AUTH)
        call("get", "/v1/gate/ta", headers=AUTH)
        call("post", "/v1/gate/session", headers=AUTH, json={"password": settings.gate_password})
        call("get", "/v1/content-gate", headers=AUTH)
        call("post", "/v1/images", headers=AUTH)
        call("get", "/v1/images/{image_id}", "/v1/images/missing", headers=AUTH)
        call("post", "/v1/images/{image_id}/refs/{item_id}", "/v1/images/missing/refs/item", headers=AUTH)
        call("delete", "/v1/images/{image_id}/refs/{item_id}", "/v1/images/missing/refs/item", headers=AUTH)

    # 契约中的每个操作都被真实请求校验过，新增路由而漏测会在这里暴露。
    declared = {(m, p) for p, ops in committed["paths"].items() for m in ops}
    assert declared == contract.covered, f"未经响应校验的操作: {sorted(declared - contract.covered)}"

    # 校验器本身有效：删去响应中的必填字段即被判为不合格。
    pointer = _pointer("components", "schemas", "Manifest")
    body = manifest.json()
    assert contract.errors(pointer, body) == []
    assert contract.errors(pointer, {k: v for k, v in body.items() if k != "today"}) != []


def test_app_version_without_release_metadata(client: TestClient) -> None:
    response = client.get("/v1/app-version", headers=AUTH)
    assert response.status_code == 404
    assert response.json() == {"detail": "APP_VERSION_NOT_CONFIGURED"}

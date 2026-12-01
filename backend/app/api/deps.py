"""路由共用的依赖：取进程单例、Bearer 鉴权、ETag 比对与日期参数校验。"""

from __future__ import annotations

import hmac
from typing import Annotated

from fastapi import Depends, HTTPException, Request, Response, status
from fastapi.exceptions import RequestValidationError
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer

from app.runtime import Runtime
from app.store.dayfiles import is_valid_date

_bearer = HTTPBearer(auto_error=False, description="配置文件下发的访问令牌")


def get_runtime(request: Request) -> Runtime:
    runtime: Runtime = request.app.state.runtime
    return runtime


RuntimeDep = Annotated[Runtime, Depends(get_runtime)]
CredentialsDep = Annotated[HTTPAuthorizationCredentials | None, Depends(_bearer)]


def token_is_valid(runtime: Runtime, credentials: HTTPAuthorizationCredentials | None) -> bool:
    """逐个令牌做常量时间比较。未配置任何令牌时恒为 False。"""
    presented = credentials.credentials if credentials is not None else ""
    if not presented:
        return False
    return any(hmac.compare_digest(presented.encode(), t.encode()) for t in runtime.settings.tokens)


def require_token(runtime: RuntimeDep, credentials: CredentialsDep) -> None:
    """缺少或不匹配令牌一律 401，客户端据此进入 AUTH_FAILED 态（需求 3.3）。

    响应不区分「缺少」与「错误」，不给探测者额外信息。
    """
    if not token_is_valid(runtime, credentials):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="UNAUTHORIZED",
            headers={"WWW-Authenticate": "Bearer"},
        )


def quote_etag(value: str) -> str:
    return f'"{value}"'


def etag_matches(header: str | None, value: str) -> bool:
    """If-None-Match 弱比较：支持 *、逗号分隔的多个值与 W/ 前缀。"""
    if not header:
        return False
    if header.strip() == "*":
        return True
    for part in header.split(","):
        token = part.strip()
        if token.startswith("W/"):
            token = token[2:]
        if token.strip('"') == value:
            return True
    return False


def not_modified(etag: str, extra: dict[str, str] | None = None) -> Response:
    headers = {"ETag": quote_etag(etag), **(extra or {})}
    return Response(status_code=status.HTTP_304_NOT_MODIFIED, headers=headers)


def check_range(start: str | None, end: str | None) -> None:
    """from / to 均为可选的 YYYY-MM-DD，两端均含；格式不对或倒置时 422。

    以 RequestValidationError 抛出，使响应体与框架校验失败同为契约中的 HTTPValidationError，
    客户端只需处理一种 422 结构。
    """
    errors: list[dict[str, object]] = []
    for name, value in (("from", start), ("to", end)):
        if value is not None and not is_valid_date(value):
            errors.append(_query_error(name, value, "不是有效的 YYYY-MM-DD 日期"))
    if not errors and start is not None and end is not None and start > end:
        errors.append(_query_error("from", start, "from 晚于 to"))
    if errors:
        raise RequestValidationError(errors)


def _query_error(name: str, value: str, msg: str) -> dict[str, object]:
    return {"type": "value_error", "loc": ("query", name), "msg": msg, "input": value}

"""FastAPI 应用入口：`uvicorn app.main:app`。

启动顺序：读环境变量 → 打开 SQLite → 派生全部封面并建立日文件索引 → 开始接受请求。
封面派生放在接受请求之前，使第一次同步就拿到稳定的 contentHash（技术方案 3.11）。
"""

from __future__ import annotations

import asyncio
import contextlib
import logging
from collections.abc import AsyncIterator
from contextlib import asynccontextmanager

from fastapi import Depends, FastAPI
from fastapi.middleware.cors import CORSMiddleware
from fastapi.routing import APIRoute

from app import __version__
from app.api import app_version, covers, days, evaluations, gate, health, images, userdata
from app.api.deps import require_token
from app.config import Settings
from app.runtime import Runtime

log = logging.getLogger(__name__)

UNAUTHORIZED: dict[int | str, dict[str, str]] = {401: {"description": "缺少或无效的访问令牌"}}


def _operation_id(route: APIRoute) -> str:
    return route.name


async def _inspection_loop(runtime: Runtime) -> None:
    while True:
        await asyncio.sleep(runtime.seconds_until_next_inspection())
        try:
            await asyncio.to_thread(runtime.inspect)
        except Exception:
            log.exception("每日巡检失败，下一次按计划继续")


def create_app(settings: Settings | None = None) -> FastAPI:
    resolved = settings or Settings.from_env()

    @asynccontextmanager
    async def lifespan(app: FastAPI) -> AsyncIterator[None]:
        if not logging.getLogger().handlers:
            logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(name)s %(message)s")
        if not resolved.tokens:
            log.warning("未设置 LINGLING_TOKEN，除 /v1/health 外的接口全部返回 401")
        runtime = Runtime(resolved)
        await asyncio.to_thread(runtime.start)
        app.state.runtime = runtime
        task = asyncio.create_task(_inspection_loop(runtime))
        executor_task = asyncio.create_task(runtime.executor.run()) if runtime.executor is not None else None
        try:
            yield
        finally:
            if runtime.executor is not None:
                runtime.executor.stop()
            if executor_task is not None:
                executor_task.cancel()
                with contextlib.suppress(asyncio.CancelledError):
                    await executor_task
            task.cancel()
            with contextlib.suppress(asyncio.CancelledError):
                await task
            runtime.close()

    app = FastAPI(
        title="LingLing 后端",
        version=__version__,
        description="单机后端：日清单、日文件、评估结果、封面与用户资产。契约见 contracts/openapi.yaml。",
        lifespan=lifespan,
        # operationId 取路由 name（如 getManifest），客户端由契约生成的方法名因此稳定可读。
        generate_unique_id_function=_operation_id,
    )
    app.add_middleware(
        CORSMiddleware,
        allow_origin_regex=resolved.cors_origin_regex,
        allow_origins=list(resolved.cors_origins),
        allow_methods=["GET", "POST", "DELETE"],
        allow_headers=["Authorization", "Content-Type", "If-None-Match", "X-Gate-Session"],
        expose_headers=["ETag"],
        max_age=600,
    )
    protected = [Depends(require_token)]
    for module in (days, evaluations, covers, userdata, gate, images, app_version):
        app.include_router(module.router, dependencies=protected, responses=UNAUTHORIZED)
    app.include_router(health.router)
    return app


app = create_app()

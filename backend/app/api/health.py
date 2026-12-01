"""健康检查（技术方案 3.2、4.5、8.6）。

不带令牌也可达，供启动冒烟与 launchd 存活探测使用，此时只返回状态与版本。
带有效令牌时附带明细：聊天数据所在磁盘余量、导入时间与文件问题清单不对未鉴权方暴露。
"""

from __future__ import annotations

from fastapi import APIRouter

from app import __version__
from app.api.deps import CredentialsDep, RuntimeDep, token_is_valid
from app.api.schemas import FileProblem, Health, HealthDetail, HealthStatus

router = APIRouter(prefix="/v1", tags=["health"])

# 低于该余量时客户端设置页同步分组显示提示（技术方案 4.5）。
DISK_LOW_BYTES = 5 * 1024**3

EVALUATOR_NOT_CONFIGURED = "NOT_CONFIGURED"


@router.get("/health", response_model=Health, response_model_exclude_none=True, name="getHealth")
def health(runtime: RuntimeDep, credentials: CredentialsDep) -> Health:
    runtime.days.refresh()
    covers = runtime.covers.state
    disk_free = runtime.disk_free_bytes()
    invalid = runtime.days.invalid
    degraded = bool(covers.problems) or bool(invalid) or disk_free < DISK_LOW_BYTES
    status = HealthStatus.DEGRADED if degraded else HealthStatus.OK
    if not token_is_valid(runtime, credentials):
        return Health(status=status, version=__version__)
    progress = runtime.store.progress()
    detail = HealthDetail(
        queue_depth=progress.queued + progress.running,
        disk_free_bytes=disk_free,
        disk_low=disk_free < DISK_LOW_BYTES,
        last_import_at=runtime.days.last_updated_at(),
        day_count=len(runtime.days.entries()),
        cover_version=covers.cover_version,
        cover_problems=[FileProblem(file=k, reason=v) for k, v in sorted(covers.problems.items())],
        invalid_day_files=[FileProblem(file=k, reason=v) for k, v in sorted(invalid.items())],
        evaluator=runtime.evaluator_status,
    )
    return Health(status=status, version=__version__, detail=detail)

"""应用发布信息（技术方案 8.1）。"""

from fastapi import APIRouter, HTTPException

from app.api.deps import RuntimeDep
from app.api.schemas import AppVersion

router = APIRouter(prefix="/v1", tags=["app-version"])


@router.get(
    "/app-version",
    response_model=AppVersion,
    name="getAppVersion",
    responses={404: {"description": "应用发布信息尚未配置"}},
)
def get_app_version(runtime: RuntimeDep) -> AppVersion:
    settings = runtime.settings
    if not settings.app_version or not settings.app_download_url:
        raise HTTPException(404, "APP_VERSION_NOT_CONFIGURED")
    return AppVersion(
        version=settings.app_version,
        download_url=settings.app_download_url,
        size_bytes=settings.app_size_bytes,
        release_notes=settings.app_release_notes,
    )

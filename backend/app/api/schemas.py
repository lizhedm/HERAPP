"""接口的请求与响应模型，字段名在线上为 camelCase（需求 3.9、14 章）。

这些模型是 `contracts/openapi.yaml` 的来源：客户端 Dart 模型由契约生成，
改字段即改契约，CI 的契约校验会要求同步导出。
"""

from __future__ import annotations

from enum import StrEnum
from typing import Annotated, Any

from pydantic import BaseModel, ConfigDict, Field
from pydantic.alias_generators import to_camel

from app.userdata.arbiter import Verdict, WriteBackEntity

DateStr = Annotated[str, Field(pattern=r"^\d{4}-\d{2}-\d{2}$", examples=["2026-11-13"])]


class ApiModel(BaseModel):
    model_config = ConfigDict(alias_generator=to_camel, populate_by_name=True, frozen=True)


# ── 清单与日文件 ──────────────────────────────────────────────


class ManifestDay(ApiModel):
    date: DateStr
    file: str = Field(description="相对 /v1/ 的日文件路径", examples=["days/2026-11-13.json"])
    updated_at: str = Field(description="日文件最近一次写入时刻，ISO 8601 UTC")
    etag: str = Field(description="日文件内容哈希，客户端据此判定是否增量拉取")
    message_count: int = Field(description="不含系统消息的消息条数")
    interaction: dict[str, int] = Field(default_factory=dict, description="日文件中的互动统计数量摘要")


class Manifest(ApiModel):
    version: int = Field(description="日期集合或任一 etag 变化时加一")
    timezone: str = Field(description="日期归属的权威时区（需求 6.1）")
    today: DateStr = Field(description="按权威时区计算的当天，即进行中日期（需求 6.3）")
    days: list[ManifestDay]


# ── 评估 ──────────────────────────────────────────────────────


class EvaluationStatus(StrEnum):
    PENDING = "PENDING"
    RUNNING = "RUNNING"
    SUCCESS = "SUCCESS"
    FAILED = "FAILED"
    STALE = "STALE"


class Evaluation(ApiModel):
    """AI 原始结果。天气、封面等级、高光等派生值由客户端 ling_core 计算，不在此出现。"""

    date: DateStr
    status: EvaluationStatus
    overall_score: int | None
    emotion_type: str | None
    emotion_score: int | None
    intimacy_score: int | None
    summary: str | None
    highlights: list[str]
    fun_moments: list[str]
    observations: dict[str, list[str]] = Field(default_factory=dict)
    prompt_version: str | None
    file_hash: str | None
    eval_version: int
    evaluated_at: int | None = Field(description="Unix 毫秒")
    fail_reason: str | None = None


class EvaluationList(ApiModel):
    evaluations: list[Evaluation]


class EnqueueRequest(ApiModel):
    dates: list[DateStr] = Field(max_length=3660)
    force: bool = Field(default=False, description="越过缓存键重新评估，用于手动「重新评估」")


class EnqueueOutcome(StrEnum):
    QUEUED = "QUEUED"
    ALREADY_QUEUED = "ALREADY_QUEUED"
    DEFERRED = "DEFERRED"
    CACHED = "CACHED"
    NO_MESSAGES = "NO_MESSAGES"
    IN_PROGRESS = "IN_PROGRESS"
    UNKNOWN_DATE = "UNKNOWN_DATE"


class EnqueueResult(ApiModel):
    date: DateStr
    status: EvaluationStatus = Field(description="入队后该日期的评估状态")
    outcome: EnqueueOutcome


class EnqueueResponse(ApiModel):
    results: list[EnqueueResult]


class Progress(ApiModel):
    queued: int
    running: int
    done: int
    failed: int


class CancelEvaluationsResponse(ApiModel):
    cancelled: int = Field(description="本次移除的待执行任务数")


class AppVersion(ApiModel):
    version: str
    download_url: str
    size_bytes: int = 0
    release_notes: str = ""


# ── 封面 ──────────────────────────────────────────────────────


class CoverAssignment(ApiModel):
    date: DateStr
    cover_id: str
    content_hash: str = Field(examples=["sha256:9f2c4e…"])
    bytes: int


class CoverList(ApiModel):
    cover_version: str = Field(examples=["c-3f9a1b2e"])
    covers: list[CoverAssignment]


# ── 用户资产 ──────────────────────────────────────────────────


class UserRecordIn(ApiModel):
    entity: WriteBackEntity
    entity_key: str = Field(min_length=1, max_length=200)
    payload: dict[str, Any]
    updated_at: int = Field(ge=0, description="客户端写入时刻，Unix 毫秒")


class UserRecordOut(ApiModel):
    entity: WriteBackEntity
    entity_key: str
    payload: dict[str, Any]
    updated_at: int
    seq: int = Field(description="服务端单调序号，作为 since 水位")


class UserWriteResult(ApiModel):
    entity: WriteBackEntity
    entity_key: str
    verdict: Verdict
    record: UserRecordOut = Field(description="裁决后后端保存的记录；STALE 时即远端较新的版本")


class UserWriteResponse(ApiModel):
    results: list[UserWriteResult]


class UserRecordPage(ApiModel):
    watermark: int = Field(description="本次返回的最大 seq，下次以它作为 since")
    records: list[UserRecordOut]


# ── 健康检查 ──────────────────────────────────────────────────


class HealthStatus(StrEnum):
    OK = "OK"
    DEGRADED = "DEGRADED"


class FileProblem(ApiModel):
    file: str
    reason: str


class HealthDetail(ApiModel):
    queue_depth: int
    disk_free_bytes: int
    disk_low: bool = Field(description="磁盘余量低于 5 GB（技术方案 4.5）")
    last_import_at: str | None
    day_count: int
    cover_version: str
    cover_problems: list[FileProblem]
    invalid_day_files: list[FileProblem]
    evaluator: str = Field(description="评估执行器状态，本期未接入 DeepSeek 时为 NOT_CONFIGURED")


class GateCredential(ApiModel):
    password_hash: str
    salt: str
    algo: str
    updated_at: str


class ImageUploadResponse(ApiModel):
    image_id: str
    content_hash: str
    width: int
    height: int
    bytes: int


class ImageRefResponse(ApiModel):
    added: bool | None = None
    removed: bool | None = None


class Health(ApiModel):
    status: HealthStatus
    version: str
    detail: HealthDetail | None = Field(
        default=None, description="携带有效令牌时返回；未鉴权的探测只拿到存活与版本"
    )

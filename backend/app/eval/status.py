"""对外下发的评估状态判定（需求 14.19、6.2）。

状态由三份事实在读取时合成：评估记录、当前日文件哈希、队列状态。不落库的理由见
`app/store/db.py` 的模块说明。

两条口径需要说明：

- 只有日文件哈希变化使成功记录转为 `STALE`。提示词版本提升后，历史日期保留原结果与原
  `promptVersion` 且状态保持 `SUCCESS`（需求 6.2「提示词版本策略」、技术方案 5.2 专项），
  这比 14.19 的概括表述更具体，按它执行。
- 已有成功结果的日期再次入队（手动「重新评估」或文件变更后重评）期间仍下发上次的
  `SUCCESS` 或 `STALE`，客户端照常展示上次结果，不退回待评估外观（需求 4.4、7.2）。
"""

from __future__ import annotations

from app.store.db import EvaluationRecord

SUCCESS = "SUCCESS"


def effective_status(
    record: EvaluationRecord | None, current_file_hash: str | None, queue_state: str | None
) -> str:
    if record is not None and record.status == SUCCESS:
        if current_file_hash is not None and record.file_hash != current_file_hash:
            return "STALE"
        return SUCCESS
    if queue_state == "running":
        return "RUNNING"
    if queue_state == "queued":
        return "PENDING"
    if record is not None and record.status == "FAILED":
        return "FAILED"
    return "PENDING"

"""后端 SQLite：评估结果、评估队列、清单版本、用户资产。

评估结果只存 AI 原始值（技术方案 3.1）：天气、封面等级、高光由客户端用 ling_core 派生，
这里不出现任何派生字段，规则调整因此不触发后端迁移。

`STALE` 不落库而在读取时判定（`app/eval/status.py`）：已成功的记录在日文件哈希变化后
即为待重评。落库会多出一份需要与日文件保持同步的状态，读取时判定则不会过期。
"""

from __future__ import annotations

import datetime as dt
import json
import sqlite3
import threading
import time
from collections.abc import Iterator, Sequence
from contextlib import contextmanager
from dataclasses import dataclass, field
from pathlib import Path

from app.userdata.arbiter import Stored, Verdict, decide

SCHEMA_VERSION = 5

SCHEMA = """
CREATE TABLE IF NOT EXISTS daily_evaluation (
  date           TEXT PRIMARY KEY,
  overall_score  INTEGER,
  emotion_type   TEXT,
  emotion_score  INTEGER,
  intimacy_score INTEGER,
  summary        TEXT,
  highlights     TEXT NOT NULL DEFAULT '[]',
  fun_moments    TEXT NOT NULL DEFAULT '[]',
  observations   TEXT NOT NULL DEFAULT '{}',
  prompt_version TEXT,
  file_hash      TEXT,
  eval_version   INTEGER NOT NULL DEFAULT 1,
  evaluated_at   INTEGER,
  status         TEXT NOT NULL,
  fail_reason    TEXT
);
CREATE INDEX IF NOT EXISTS idx_eval_status ON daily_evaluation(status);

-- 一批评估从队列由空变为非空时开始，done 与 failed 行保留到下一批开始，
-- 使 /v1/evaluations/progress 能给出本批的「已完成 / 总数」。
CREATE TABLE IF NOT EXISTS eval_queue (
  date        TEXT PRIMARY KEY,
  state       TEXT NOT NULL CHECK (state IN ('queued', 'running', 'done', 'failed')),
  priority    INTEGER NOT NULL DEFAULT 0,
  force       INTEGER NOT NULL DEFAULT 0,
  enqueued_at INTEGER NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_queue_order ON eval_queue(state, priority DESC, date DESC);

CREATE TABLE IF NOT EXISTS manifest_state (
  id         INTEGER PRIMARY KEY CHECK (id = 1),
  version    INTEGER NOT NULL,
  digest     TEXT NOT NULL,
  updated_at TEXT NOT NULL
);

-- 6 类用户资产共用一张表，payload 为客户端提交的字段集。seq 是服务端单调序号，
-- 作为 GET /v1/userdata?since 的水位：客户端时钟不参与水位，多端时钟偏差不会漏拉。
CREATE TABLE IF NOT EXISTS user_record (
  entity     TEXT NOT NULL,
  entity_key TEXT NOT NULL,
  payload    TEXT NOT NULL,
  updated_at INTEGER NOT NULL,
  seq        INTEGER NOT NULL,
  PRIMARY KEY (entity, entity_key)
);
CREATE INDEX IF NOT EXISTS idx_user_record_seq ON user_record(seq);

CREATE TABLE IF NOT EXISTS gate (
  scope TEXT PRIMARY KEY,
  password_hash TEXT NOT NULL,
  salt TEXT NOT NULL,
  algo TEXT NOT NULL,
  updated_at TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS content_gate (
  scope TEXT PRIMARY KEY,
  password_hash TEXT NOT NULL,
  salt TEXT NOT NULL,
  algo TEXT NOT NULL,
  updated_at TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS gate_ta (
  scope TEXT PRIMARY KEY,
  password_hash TEXT NOT NULL,
  salt TEXT NOT NULL,
  algo TEXT NOT NULL,
  updated_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS image (
  image_id TEXT PRIMARY KEY,
  content_hash TEXT NOT NULL UNIQUE,
  bytes INTEGER NOT NULL,
  width INTEGER NOT NULL,
  height INTEGER NOT NULL,
  ref_count INTEGER NOT NULL DEFAULT 0,
  unreferenced_at INTEGER,
  created_at INTEGER NOT NULL
);
CREATE TABLE IF NOT EXISTS image_ref (
  item_id TEXT NOT NULL,
  image_id TEXT NOT NULL REFERENCES image(image_id) ON DELETE CASCADE,
  created_at INTEGER NOT NULL,
  PRIMARY KEY (item_id, image_id)
);
CREATE INDEX IF NOT EXISTS idx_image_unref ON image(unreferenced_at);
"""


@dataclass(frozen=True)
class EvaluationRecord:
    date: str
    status: str
    overall_score: int | None
    emotion_type: str | None
    emotion_score: int | None
    intimacy_score: int | None
    summary: str | None
    highlights: list[str]
    fun_moments: list[str]
    prompt_version: str | None
    file_hash: str | None
    eval_version: int
    evaluated_at: int | None
    fail_reason: str | None
    observations: dict[str, list[str]] = field(default_factory=dict)


@dataclass(frozen=True)
class QueueProgress:
    queued: int
    running: int
    done: int
    failed: int


@dataclass(frozen=True)
class UserRecord:
    entity: str
    entity_key: str
    payload_json: str
    updated_at: int
    seq: int


@dataclass(frozen=True)
class UserWrite:
    verdict: Verdict
    record: UserRecord


def _now_ms() -> int:
    return int(time.time() * 1000)


def _json_list(raw: object) -> list[str]:
    if not isinstance(raw, str):
        return []
    try:
        value = json.loads(raw)
    except ValueError:
        return []
    return [str(v) for v in value] if isinstance(value, list) else []


def _json_object(raw: object) -> dict[str, list[str]]:
    if not isinstance(raw, str):
        return {}
    try:
        value = json.loads(raw)
    except ValueError:
        return {}
    if not isinstance(value, dict):
        return {}
    return {str(k): [str(item) for item in v] for k, v in value.items() if isinstance(v, list)}


class Store:
    def __init__(self, path: Path) -> None:
        self.path = path
        path.parent.mkdir(parents=True, exist_ok=True)
        self._lock = threading.Lock()
        self._conn = sqlite3.connect(path, check_same_thread=False, isolation_level=None)
        self._conn.row_factory = sqlite3.Row
        self._conn.execute("PRAGMA journal_mode=WAL")
        self._conn.execute("PRAGMA foreign_keys=ON")
        self._migrate()

    def close(self) -> None:
        with self._lock:
            self._conn.close()

    @contextmanager
    def _tx(self) -> Iterator[sqlite3.Connection]:
        with self._lock:
            self._conn.execute("BEGIN IMMEDIATE")
            try:
                yield self._conn
            except BaseException:
                self._conn.execute("ROLLBACK")
                raise
            self._conn.execute("COMMIT")

    def _migrate(self) -> None:
        with self._lock:
            current = int(self._conn.execute("PRAGMA user_version").fetchone()[0])
            if current < SCHEMA_VERSION:
                self._conn.executescript(SCHEMA)
                columns = {row[1] for row in self._conn.execute("PRAGMA table_info(daily_evaluation)")}
                if "observations" not in columns:
                    self._conn.execute("ALTER TABLE daily_evaluation ADD COLUMN observations TEXT NOT NULL DEFAULT '{}'" )
                self._conn.execute(f"PRAGMA user_version = {SCHEMA_VERSION}")

    # ── 执行队列 ──────────────────────────────────────────────

    def recover_running(self) -> None:
        """评估服务重启后重新领取此前中断的任务。"""
        with self._tx() as conn:
            conn.execute("UPDATE eval_queue SET state = 'queued' WHERE state = 'running'")

    def claim_next(self) -> tuple[str, bool] | None:
        """原子地领取一条最高优先级、日期倒序任务。"""
        with self._tx() as conn:
            row = conn.execute(
                "SELECT date, force FROM eval_queue WHERE state = 'queued' "
                "ORDER BY priority DESC, date DESC LIMIT 1"
            ).fetchone()
            if row is None:
                return None
            conn.execute("UPDATE eval_queue SET state = 'running' WHERE date = ?", (row["date"],))
            return str(row["date"]), bool(row["force"])

    def finish_queue(self, date: str, *, success: bool) -> None:
        with self._tx() as conn:
            conn.execute(
                "UPDATE eval_queue SET state = ? WHERE date = ?", ("done" if success else "failed", date)
            )

    def queue_rows(self) -> list[tuple[str, str, bool]]:
        with self._lock:
            rows = self._conn.execute(
                "SELECT date, state, force FROM eval_queue ORDER BY priority DESC, date DESC"
            ).fetchall()
        return [(str(r["date"]), str(r["state"]), bool(r["force"])) for r in rows]

    # ── 门禁凭据 ──────────────────────────────────────────────

    def gate_credential(self, scope: str) -> dict[str, str] | None:
        table = {"content": "content_gate", "gate_ta": "gate_ta"}.get(scope, "gate")
        with self._lock:
            row = self._conn.execute(f"SELECT * FROM {table} WHERE scope = ?", (scope,)).fetchone()
        return dict(row) if row is not None else None

    def upsert_gate(self, scope: str, password_hash: str, salt: str, algo: str, updated_at: str) -> None:
        table = {"content": "content_gate", "gate_ta": "gate_ta"}.get(scope, "gate")
        with self._tx() as conn:
            conn.execute(
                f"INSERT INTO {table} (scope, password_hash, salt, algo, updated_at) "
                "VALUES (?, ?, ?, ?, ?) ON CONFLICT(scope) DO UPDATE SET "
                "password_hash=excluded.password_hash, salt=excluded.salt, "
                "algo=excluded.algo, updated_at=excluded.updated_at",
                (scope, password_hash, salt, algo, updated_at),
            )

    # ── 图片 ──────────────────────────────────────────────────

    def image_by_hash(self, content_hash: str) -> dict[str, object] | None:
        with self._lock:
            row = self._conn.execute("SELECT * FROM image WHERE content_hash = ?", (content_hash,)).fetchone()
        return dict(row) if row is not None else None

    def image(self, image_id: str) -> dict[str, object] | None:
        with self._lock:
            row = self._conn.execute("SELECT * FROM image WHERE image_id = ?", (image_id,)).fetchone()
        return dict(row) if row is not None else None

    def insert_image(
        self, image_id: str, content_hash: str, size: int, width: int, height: int, created_at: int
    ) -> None:
        with self._tx() as conn:
            conn.execute(
                "INSERT INTO image "
                "(image_id, content_hash, bytes, width, height, created_at, unreferenced_at) "
                "VALUES (?, ?, ?, ?, ?, ?, ?)",
                (image_id, content_hash, size, width, height, created_at, created_at),
            )

    def add_image_ref(self, item_id: str, image_id: str, created_at: int) -> bool:
        with self._tx() as conn:
            existing = conn.execute(
                "SELECT 1 FROM image_ref WHERE item_id = ? AND image_id = ?", (item_id, image_id)
            ).fetchone()
            if existing is not None:
                return False
            conn.execute("INSERT INTO image_ref VALUES (?, ?, ?)", (item_id, image_id, created_at))
            conn.execute(
                "UPDATE image SET ref_count = ref_count + 1, unreferenced_at = NULL WHERE image_id = ?",
                (image_id,),
            )
            return True

    def replace_image_ref(self, item_id: str, image_id: str, now: int) -> None:
        """在同一事务内把条目的图片引用替换为 image_id。"""
        with self._tx() as conn:
            old = conn.execute("SELECT image_id FROM image_ref WHERE item_id = ?", (item_id,)).fetchall()
            if any(row["image_id"] == image_id for row in old):
                return
            conn.execute("DELETE FROM image_ref WHERE item_id = ?", (item_id,))
            for row in old:
                conn.execute(
                    "UPDATE image SET ref_count = MAX(ref_count - 1, 0), "
                    "unreferenced_at = CASE WHEN ref_count <= 1 THEN ? ELSE unreferenced_at END "
                    "WHERE image_id = ?",
                    (now, row["image_id"]),
                )
            conn.execute(
                "INSERT OR IGNORE INTO image_ref (item_id, image_id, created_at) VALUES (?, ?, ?)",
                (item_id, image_id, now),
            )
            conn.execute(
                "UPDATE image SET ref_count = ref_count + 1, unreferenced_at = NULL WHERE image_id = ?",
                (image_id,),
            )

    def remove_image_ref(self, item_id: str, image_id: str, now: int) -> bool:
        with self._tx() as conn:
            deleted = conn.execute(
                "DELETE FROM image_ref WHERE item_id = ? AND image_id = ?", (item_id, image_id)
            ).rowcount
            if not deleted:
                return False
            conn.execute(
                "UPDATE image SET ref_count = MAX(ref_count - 1, 0), "
                "unreferenced_at = CASE WHEN ref_count <= 1 THEN ? "
                "ELSE unreferenced_at END WHERE image_id = ?",
                (now, image_id),
            )
            return True

    def purge_images(self, before: int) -> list[tuple[str, str]]:
        with self._tx() as conn:
            rows = conn.execute(
                "SELECT image_id, content_hash FROM image WHERE ref_count = 0 "
                "AND unreferenced_at IS NOT NULL AND unreferenced_at < ?",
                (before,),
            ).fetchall()
            ids = [(str(row["image_id"]), str(row["content_hash"])) for row in rows]
            conn.executemany("DELETE FROM image WHERE image_id = ?", [(image_id,) for image_id, _ in ids])
            return ids

    # ── 清单版本 ──────────────────────────────────────────────

    def manifest_version(self, digest: str) -> int:
        """日期集合或任一 etag 变化时版本号加一，未变时返回原值。"""
        with self._tx() as conn:
            row = conn.execute("SELECT version, digest FROM manifest_state WHERE id = 1").fetchone()
            if row is None:
                version = 1
                conn.execute(
                    "INSERT INTO manifest_state (id, version, digest, updated_at) VALUES (1, ?, ?, ?)",
                    (version, digest, dt.datetime.now(dt.UTC).isoformat()),
                )
                return version
            if row["digest"] == digest:
                return int(row["version"])
            version = int(row["version"]) + 1
            conn.execute(
                "UPDATE manifest_state SET version = ?, digest = ?, updated_at = ? WHERE id = 1",
                (version, digest, dt.datetime.now(dt.UTC).isoformat()),
            )
            return version

    # ── 评估结果 ──────────────────────────────────────────────

    def evaluation_snapshot(
        self, start: str | None, end: str | None
    ) -> list[tuple[str, EvaluationRecord | None, str | None]]:
        sql = """
            WITH dates AS (
                SELECT date FROM daily_evaluation
                UNION
                SELECT date FROM eval_queue WHERE state = 'running'
            )
            SELECT dates.date AS requested_date, daily_evaluation.*, eval_queue.state AS queue_state
            FROM dates LEFT JOIN daily_evaluation USING (date) LEFT JOIN eval_queue USING (date)
            WHERE 1 = 1
        """
        args: list[str] = []
        if start is not None:
            sql += " AND dates.date >= ?"
            args.append(start)
        if end is not None:
            sql += " AND dates.date <= ?"
            args.append(end)
        with self._lock:
            rows = self._conn.execute(sql + " ORDER BY dates.date", args).fetchall()
        return [
            (
                row["requested_date"],
                self._record(row) if row["date"] is not None else None,
                row["queue_state"],
            )
            for row in rows
        ]

    def evaluation(self, date: str) -> EvaluationRecord | None:
        with self._lock:
            row = self._conn.execute("SELECT * FROM daily_evaluation WHERE date = ?", (date,)).fetchone()
        return self._record(row) if row is not None else None

    def save_evaluation(self, record: EvaluationRecord) -> EvaluationRecord:
        """写入一条评估结果，evalVersion 首次为 1，此后每次重评加一（需求 6.2）。"""
        with self._tx() as conn:
            row = conn.execute(
                "SELECT * FROM daily_evaluation WHERE date = ?", (record.date,)
            ).fetchone()
            if record.status == "FAILED" and row is not None and row["status"] == "SUCCESS":
                updated = conn.execute(
                    "UPDATE daily_evaluation SET fail_reason = ? WHERE date = ? RETURNING *",
                    (record.fail_reason, record.date),
                ).fetchone()
                return self._record(updated)
            version = 1 if row is None else int(row["eval_version"]) + 1
            conn.execute(
                """
                INSERT OR REPLACE INTO daily_evaluation (
                  date, overall_score, emotion_type, emotion_score, intimacy_score, summary,
                  highlights, fun_moments, observations, prompt_version, file_hash, eval_version, evaluated_at,
                  status, fail_reason
                ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                """,
                (
                    record.date,
                    record.overall_score,
                    record.emotion_type,
                    record.emotion_score,
                    record.intimacy_score,
                    record.summary,
                    json.dumps(record.highlights, ensure_ascii=False),
                    json.dumps(record.fun_moments, ensure_ascii=False),
                    json.dumps(record.observations, ensure_ascii=False),
                    record.prompt_version,
                    record.file_hash,
                    version,
                    record.evaluated_at if record.evaluated_at is not None else _now_ms(),
                    record.status,
                    record.fail_reason,
                ),
            )
        saved = self.evaluation(record.date)
        assert saved is not None
        return saved

    @staticmethod
    def _record(row: sqlite3.Row) -> EvaluationRecord:
        return EvaluationRecord(
            date=row["date"],
            status=row["status"],
            overall_score=row["overall_score"],
            emotion_type=row["emotion_type"],
            emotion_score=row["emotion_score"],
            intimacy_score=row["intimacy_score"],
            summary=row["summary"],
            highlights=_json_list(row["highlights"]),
            fun_moments=_json_list(row["fun_moments"]),
            observations=_json_object(row["observations"] if "observations" in row.keys() else "{}"),
            prompt_version=row["prompt_version"],
            file_hash=row["file_hash"],
            eval_version=int(row["eval_version"]),
            evaluated_at=row["evaluated_at"],
            fail_reason=row["fail_reason"],
        )

    # ── 评估队列 ──────────────────────────────────────────────

    def queue_states(self, dates: Sequence[str]) -> dict[str, str]:
        if not dates:
            return {}
        marks = ",".join("?" for _ in dates)
        with self._lock:
            rows = self._conn.execute(
                f"SELECT date, state FROM eval_queue WHERE date IN ({marks})", list(dates)
            ).fetchall()
        return {r["date"]: r["state"] for r in rows}

    def enqueue(self, dates: Sequence[str], *, front: bool, force: bool) -> None:
        """入队。已在 queued 或 running 的日期不重复入队，队列为空时先清掉上一批的完成记录。"""
        if not dates:
            return
        now = _now_ms()
        with self._tx() as conn:
            active = conn.execute(
                "SELECT COUNT(*) FROM eval_queue WHERE state IN ('queued', 'running')"
            ).fetchone()[0]
            if active == 0:
                conn.execute("DELETE FROM eval_queue WHERE state IN ('done', 'failed')")
            for date in dates:
                row = conn.execute("SELECT state FROM eval_queue WHERE date = ?", (date,)).fetchone()
                if row is not None and row["state"] in ("queued", "running"):
                    if front:
                        conn.execute("UPDATE eval_queue SET priority = 1 WHERE date = ?", (date,))
                    continue
                conn.execute(
                    "INSERT OR REPLACE INTO eval_queue (date, state, priority, force, enqueued_at) "
                    "VALUES (?, 'queued', ?, ?, ?)",
                    (date, 1 if front else 0, 1 if force else 0, now),
                )

    def clear_queued(self) -> int:
        """清空待执行任务，正在执行的保留（需求 3.4 的取消语义）。"""
        with self._tx() as conn:
            return conn.execute("DELETE FROM eval_queue WHERE state = 'queued'").rowcount

    def progress(self) -> QueueProgress:
        with self._lock:
            rows = self._conn.execute("SELECT state, COUNT(*) AS n FROM eval_queue GROUP BY state").fetchall()
        counts = {r["state"]: int(r["n"]) for r in rows}
        return QueueProgress(
            queued=counts.get("queued", 0),
            running=counts.get("running", 0),
            done=counts.get("done", 0),
            failed=counts.get("failed", 0),
        )

    # ── 用户资产 ──────────────────────────────────────────────

    def write_user_record(
        self, entity: str, entity_key: str, payload_json: str, updated_at: int
    ) -> UserWrite:
        """按 updatedAt 裁决后写入。读、裁决、写在同一事务内，并发提交不会交错。"""
        with self._tx() as conn:
            row = conn.execute(
                "SELECT * FROM user_record WHERE entity = ? AND entity_key = ?", (entity, entity_key)
            ).fetchone()
            stored = Stored(row["payload"], int(row["updated_at"])) if row is not None else None
            verdict, write = decide(stored, payload_json, updated_at)
            if write:
                seq = int(conn.execute("SELECT COALESCE(MAX(seq), 0) + 1 FROM user_record").fetchone()[0])
                conn.execute(
                    "INSERT OR REPLACE INTO user_record (entity, entity_key, payload, updated_at, seq) "
                    "VALUES (?, ?, ?, ?, ?)",
                    (entity, entity_key, payload_json, updated_at, seq),
                )
                return UserWrite(verdict, UserRecord(entity, entity_key, payload_json, updated_at, seq))
            assert row is not None
            return UserWrite(verdict, self._user_record(row))

    def user_records_since(self, since: int) -> list[UserRecord]:
        with self._lock:
            rows = self._conn.execute(
                "SELECT * FROM user_record WHERE seq > ? ORDER BY seq", (since,)
            ).fetchall()
        return [self._user_record(r) for r in rows]

    def user_record(self, entity: str, entity_key: str) -> UserRecord | None:
        with self._lock:
            row = self._conn.execute(
                "SELECT * FROM user_record WHERE entity = ? AND entity_key = ?", (entity, entity_key)
            ).fetchone()
        return self._user_record(row) if row is not None else None

    @staticmethod
    def _user_record(row: sqlite3.Row) -> UserRecord:
        return UserRecord(
            entity=row["entity"],
            entity_key=row["entity_key"],
            payload_json=row["payload"],
            updated_at=int(row["updated_at"]),
            seq=int(row["seq"]),
        )

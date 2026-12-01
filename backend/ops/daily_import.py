#!/usr/bin/env python3
from __future__ import annotations

import json
import logging
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))

from app.config import Settings  # noqa: E402
from app.importer import run_import  # noqa: E402
from app.runtime import Runtime  # noqa: E402


def main() -> int:
    logging.basicConfig(level=logging.INFO)
    runtime = Runtime(Settings.from_env())
    try:
        summary = run_import(runtime)
        log_path = runtime.settings.data_dir / "logs" / "import.log"
        log_path.parent.mkdir(parents=True, exist_ok=True)
        with log_path.open("a", encoding="utf-8") as handle:
            handle.write(json.dumps(summary, ensure_ascii=False) + "\n")
        return 0
    finally:
        runtime.close()


if __name__ == "__main__":
    raise SystemExit(main())

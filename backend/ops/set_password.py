#!/usr/bin/env python3
"""设置 gate/content scope 的 Argon2id 凭据，不保存明文。"""
from __future__ import annotations

import argparse
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))

from app.config import Settings  # noqa: E402
from app.gate import credential, upsert  # noqa: E402
from app.store.db import Store  # noqa: E402


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--scope", choices=("gate", "gate_ta", "content"), required=True)
    parser.add_argument("--password", required=True)
    args = parser.parse_args(argv)
    try:
        store = Store(Settings.from_env().db_path)
        value = upsert(store, args.scope, args.password)
        other = "content" if args.scope != "content" else "gate"
        other_value = credential(store, other)
        store.close()
    except ValueError as exc:
        parser.error(str(exc))
        return 2
    print(f"{args.scope} 密码已更新；各端将在下次成功同步后生效。")
    current_prefix = "contentGate" if args.scope == "content" else "gate"
    print(f"{current_prefix}.defaultPasswordHash={value['passwordHash']}")
    print(f"{current_prefix}.defaultSalt={value['salt']}")
    prefix = "contentGate" if other == "content" else "gate"
    print(f"{prefix}.defaultPasswordHash={other_value['passwordHash']}")
    print(f"{prefix}.defaultSalt={other_value['salt']}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

#!/usr/bin/env python3
"""每日串行导出前一天消息，再导入并入评估队列。"""

from __future__ import annotations

import os
import subprocess
import sys
from pathlib import Path


def main() -> None:
    backend = Path(__file__).resolve().parents[1]
    export_dir = backend / "chatfiles"
    env = os.environ.copy()
    env["PATH"] = f"/opt/homebrew/bin:/usr/local/bin:{env.get('PATH', '')}"

    subprocess.run(
        [sys.executable, str(backend / "export_wechat_daily.py"), "--yesterday", "--out", str(export_dir)],
        env=env,
        check=True,
    )
    env["LINGLING_IMPORTER_EXPORT_DIR"] = str(export_dir)
    subprocess.run([sys.executable, str(backend / "ops" / "daily_import.py")], env=env, check=True)


if __name__ == "__main__":
    main()

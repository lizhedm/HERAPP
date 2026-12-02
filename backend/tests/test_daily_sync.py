"""每日任务在 launchd 精简环境下仍能找到导出依赖。"""

import plistlib
import subprocess
from pathlib import Path

import pytest


def test_launchd_uses_python_entrypoint():
    backend = Path(__file__).resolve().parents[1]
    plist = plistlib.loads((backend / "ops" / "com.lingling.daily-import.plist").read_bytes())
    assert plist["ProgramArguments"] == ["__PYTHON__", "__BACKEND__/ops/daily_sync.py"]
    assert plist["StartCalendarInterval"] == {"Hour": 0, "Minute": 5}
    export_plist = plistlib.loads((backend / "ops" / "com.lingling.wechat-export.plist").read_bytes())
    assert export_plist["StartCalendarInterval"] == {"Hour": 0, "Minute": 5}


def test_python_entrypoint_exports_before_importing(monkeypatch):
    from ops import daily_sync

    calls = []

    def record(command, *, check, env=None):
        calls.append((command, check, env.copy()))

    monkeypatch.setattr(daily_sync.subprocess, "run", record)
    daily_sync.main()

    assert len(calls) == 2
    assert calls[0][0][1].endswith("/export_wechat_daily.py")
    assert calls[1][0][1].endswith("/ops/daily_import.py")
    assert all(call[1] is True for call in calls)
    assert "/opt/homebrew/bin" in calls[0][2]["PATH"].split(":")
    assert "/usr/local/bin" in calls[0][2]["PATH"].split(":")
    assert calls[1][2]["LINGLING_IMPORTER_EXPORT_DIR"].endswith("/backend/chatfiles")


def test_python_entrypoint_stops_when_export_fails(monkeypatch):
    from ops import daily_sync

    calls = []

    def fail_export(command, *, check, env=None):
        calls.append(command)
        raise subprocess.CalledProcessError(1, command)

    monkeypatch.setattr(daily_sync.subprocess, "run", fail_export)
    with pytest.raises(subprocess.CalledProcessError):
        daily_sync.main()
    assert len(calls) == 1

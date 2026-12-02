#!/bin/bash
set -euo pipefail
BACKEND="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
LABEL="com.lingling.daily-import"
PYTHON="$BACKEND/.venv/bin/python"
TARGET_DIR="$HOME/Library/LaunchAgents"
mkdir -p "$TARGET_DIR"
sed -e "s#__PYTHON__#$PYTHON#g" -e "s#__BACKEND__#$BACKEND#g" "$BACKEND/ops/$LABEL.plist" > "$TARGET_DIR/$LABEL.plist"
launchctl bootout "gui/$(id -u)/$LABEL" 2>/dev/null || true
launchctl bootstrap "gui/$(id -u)" "$TARGET_DIR/$LABEL.plist"
echo "已安装 ${LABEL}，每日 00:05 依次导出、导入前一天聊天记录并入评估队列。"

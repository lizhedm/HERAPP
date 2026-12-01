#!/bin/bash
# 装载每日 01:00 的微信聊天记录导出任务。
#
#   bash ops/install_schedule.sh            装载或重新装载
#   bash ops/install_schedule.sh --status   查看任务状态与上次退出码
#   bash ops/install_schedule.sh --run      立刻执行一次，用于验证
#   bash ops/install_schedule.sh --remove   卸载
#
# 装载到用户级 LaunchAgents 而非系统级 LaunchDaemons：导出需要读取当前用户的
# 微信数据目录，以 root 运行反而取不到该用户的完全磁盘访问权限授权。

set -euo pipefail

LABEL="com.lingling.wechat-export"
BACKEND="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TEMPLATE="$BACKEND/ops/$LABEL.plist"
TARGET_DIR="$HOME/Library/LaunchAgents"
TARGET="$TARGET_DIR/$LABEL.plist"
PYTHON="$(command -v python3)"

status() {
    if launchctl list | grep -q "$LABEL"; then
        echo "任务已装载："
        launchctl list | grep "$LABEL" | awk '{printf "  PID %s  上次退出码 %s  %s\n", $1, $2, $3}'
    else
        echo "任务未装载。"
    fi
    echo "plist：$TARGET"
    [ -f "$BACKEND/logs/export.log" ] && {
        echo "最近一次执行摘要："
        tail -n 1 "$BACKEND/logs/export.log"
    }
    return 0
}

remove() {
    launchctl bootout "gui/$(id -u)/$LABEL" 2>/dev/null || launchctl unload "$TARGET" 2>/dev/null || true
    rm -f "$TARGET"
    echo "已卸载 $LABEL"
}

case "${1:-install}" in
    --status)
        status
        ;;
    --remove)
        remove
        ;;
    --run)
        echo "立刻执行一次导出任务……"
        launchctl kickstart -p "gui/$(id -u)/$LABEL"
        echo "已触发。查看结果：bash ops/install_schedule.sh --status"
        ;;
    install|"")
        [ -f "$TEMPLATE" ] || { echo "模板不存在：$TEMPLATE" >&2; exit 1; }
        [ -n "$PYTHON" ] || { echo "未找到 python3" >&2; exit 1; }

        mkdir -p "$TARGET_DIR" "$BACKEND/logs"
        sed -e "s#__PYTHON__#$PYTHON#g" -e "s#__BACKEND__#$BACKEND#g" "$TEMPLATE" > "$TARGET"
        plutil -lint "$TARGET" > /dev/null

        # 重新装载前先卸载，使重复执行本脚本等价于一次干净装载
        launchctl bootout "gui/$(id -u)/$LABEL" 2>/dev/null || true
        launchctl bootstrap "gui/$(id -u)" "$TARGET"

        echo "已装载 $LABEL，每日 01:00 导出前一天的聊天记录。"
        echo "  python3    $PYTHON"
        echo "  后端目录   $BACKEND"
        echo "  plist      $TARGET"
        echo "  日志       $BACKEND/logs/export.log"
        echo
        echo "验证：bash ops/install_schedule.sh --run && bash ops/install_schedule.sh --status"
        ;;
    *)
        echo "用法：bash ops/install_schedule.sh [--status | --run | --remove]" >&2
        exit 1
        ;;
esac

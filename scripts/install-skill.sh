#!/bin/sh
# Copy this skill folder into the current user's DSH skills directory.
set -u
SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
SRC=$(CDPATH= cd -- "$SCRIPT_DIR/.." && pwd)
DEST_ROOT="${DSH_SKILLS_DIR:-$HOME/.dsh/skills}"
DEST="$DEST_ROOT/oppo-pad4pro-macos"

if [ "$SRC" = "$DEST" ]; then
    echo "已经在技能目录中: $DEST"
    exit 0
fi
if [ -e "$DEST" ]; then
    echo "目标已存在: $DEST"
    echo "请先备份/移走旧目录，再重新运行本脚本。"
    exit 1
fi
mkdir -p "$DEST_ROOT" || exit 1
if command -v rsync >/dev/null 2>&1; then
    rsync -a --exclude='.git' "$SRC"/ "$DEST"/ || exit 1
else
    cp -R "$SRC" "$DEST" || exit 1
    rm -rf "$DEST/.git"
fi
echo "已安装到: $DEST"
echo "重新打开一个 DeepSeek Harness 会话后，技能目录会列出 oppo-pad4pro-macos。"

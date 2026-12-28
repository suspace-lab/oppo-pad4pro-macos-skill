#!/bin/sh
# Re-acquire temporary root on OPD2409 through the installed Shark-en 2.6.10.
# This script does not flash, reboot, unlock or wipe anything.
set -u

ADB="${ADB:-adb}"
if command -v "$ADB" >/dev/null 2>&1; then
    ADB=$(command -v "$ADB")
else
    ADB="$HOME/Library/Android/sdk/platform-tools/adb"
fi
if [ ! -x "$ADB" ]; then
    echo "找不到 adb，请设置 ADB=/path/to/adb" >&2
    exit 1
fi

if ! command -v python3 >/dev/null 2>&1; then
    echo "需要 python3 来读取平板 UI 元素" >&2
    exit 1
fi

echo "等待平板进入 Android 并授权 USB 调试 ..."
online=0
for i in $(seq 1 60); do
    if [ "$("$ADB" get-state 2>/dev/null | tr -d '\r')" = "device" ]; then
        online=1
        break
    fi
    sleep 1
done
if [ "$online" -ne 1 ]; then
    echo "adb 没有看到设备。请确认平板在 Android、USB 调试已授权、没有停在 fastboot。" >&2
    "$ADB" devices -l 2>&1 | head -5
    exit 1
fi

if "$ADB" shell "su -c id" 2>/dev/null | grep -q 'uid=0(root)'; then
    echo "平板已经有临时 root，无需重复越狱："
    "$ADB" shell "su -c id"
    exit 0
fi

APK=$("$ADB" shell pm path com.shark.kty 2>/dev/null | tr -d '\r' | sed -n 's/^package://p' | head -n 1)
if [ -z "$APK" ]; then
    echo "平板上没有 com.shark.kty（Shark-en），请先安装 Shark-en 2.6.10。" >&2
    exit 1
fi

if ! "$ADB" shell 'pidof shark_shell' 2>/dev/null | grep -q '[0-9]'; then
    echo "启动 Shark Shell (wired adb) ..."
    "$ADB" shell "CLASSPATH='$APK' setsid app_process /system/bin --nice-name=shark_shell com.shark.kty.shell.ShellServer </dev/null >/dev/null 2>&1 &"
    sleep 1.5
fi

echo "打开 Shark-en ..."
"$ADB" shell 'am start -n com.shark.kty/.MainActivity' >/dev/null 2>&1
sleep 2.5

ui_tmp=$(mktemp /tmp/shark-en-ui.XXXXXX) || exit 1
trap 'rm -f "$ui_tmp"' EXIT

dump_ui() {
    "$ADB" exec-out 'uiautomator dump /dev/tty' >"$ui_tmp" 2>/dev/null
}

find_center() {
    # $1 = exact visible text; prints "x y" or nothing
    python3 - "$ui_tmp" "$1" <<'PY'
import html
import re
import sys

try:
    text = open(sys.argv[1], encoding="utf-8", errors="replace").read()
except OSError:
    sys.exit(0)
want = sys.argv[2]
for m in re.finditer(r"<node[^>]*>", text):
    node = m.group(0)
    mt = re.search(r'text="([^"]*)"', node)
    if not mt or html.unescape(mt.group(1)) != want:
        continue
    mb = re.search(r'bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"', node)
    if mb:
        x1, y1, x2, y2 = map(int, mb.groups())
        print((x1 + x2) // 2, (y1 + y2) // 2)
        sys.exit(0)
PY
}

dump_ui
center=$(find_center "一键越狱")
if [ -z "$center" ]; then
    # App may have been left on another bottom tab: return to 首页 once.
    home=$(find_center "首页")
    if [ -n "$home" ]; then
        # shellcheck disable=SC2086
        "$ADB" shell input tap $home
        sleep 1.2
        dump_ui
        center=$(find_center "一键越狱")
    fi
fi
if [ -z "$center" ]; then
    echo "没有找到「一键越狱」按钮。请确认 Shark-en 已打开、Shark Shell 已授权（首页应显示已授权）。" >&2
    grep -o 'text="[^"]*"' "$ui_tmp" 2>/dev/null | head -12 >&2
    exit 1
fi

echo "点击「一键越狱」($center) ..."
# shellcheck disable=SC2086
"$ADB" shell input tap $center

echo "等待临时 su ..."
for i in $(seq 1 80); do
    out=$("$ADB" shell "su -c id" 2>/dev/null | tr -d '\r')
    if echo "$out" | grep -q 'uid=0(root)'; then
        echo "临时 root 已获取："
        echo "  $out"
        "$ADB" shell 'echo "  selinux=$(getenforce)"; echo "  kernelsu=$(grep -i kernelsu /proc/modules | head -1)"' 2>/dev/null
        echo "提示：临时 root 会在平板重启后失效；需要时重新运行本脚本即可。"
        exit 0
    fi
    sleep 0.5
done

echo "等待 40 秒后仍未取得 root，越狱未成功。" >&2
echo "请查看 Shark-en 的「日志」页；建议重启平板清掉残留的 holder 后再运行本脚本。" >&2
exit 2

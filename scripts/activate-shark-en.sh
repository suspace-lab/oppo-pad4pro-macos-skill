#!/bin/sh
# Start Shark-en's shell server through wired adb (same method as Shark-en's docs).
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

"$ADB" wait-for-device || exit 1
APK=$("$ADB" shell pm path com.shark.kty 2>/dev/null | tr -d '\r' | sed -n 's/^package://p' | head -n 1)
if [ -z "$APK" ]; then
    echo "未找到 com.shark.kty，请先在平板上安装 Shark-en 2.6.10。" >&2
    exit 1
fi
echo "Shark-en APK: $APK"
"$ADB" shell "CLASSPATH='$APK' setsid app_process /system/bin --nice-name=shark_shell com.shark.kty.shell.ShellServer </dev/null >/dev/null 2>&1 &"
sleep 1
if "$ADB" shell 'ps -A -o NAME,ARGS 2>/dev/null | grep -q "[s]hark_shell"'; then
    echo "Shark Shell 已启动；请重新打开 Shark-en，确认首页显示已授权后再点「一键越狱」。"
else
    echo "Shark Shell 没有启动，请在 Shark-en 里检查授权/重新插拔 USB 后再试。" >&2
    exit 1
fi

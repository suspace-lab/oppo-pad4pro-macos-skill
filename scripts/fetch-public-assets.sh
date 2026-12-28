#!/bin/sh
# Download the openly redistributable assets used by this skill, verifying SHA-256.
# Proprietary assets (original 8E tool, official Shark APK, OPPO ABL) are NOT here;
# see PRIVATE_ASSETS.md.
set -u

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
ROOT=$(CDPATH= cd -- "$SCRIPT_DIR/.." && pwd)
APK_DIR="$ROOT/assets/apk"
IMG_DIR="$ROOT/assets/img"
mkdir -p "$APK_DIR" "$IMG_DIR" || exit 1

FORCE=0
if [ "${1:-}" = "--force" ]; then
    FORCE=1
elif [ $# -gt 0 ]; then
    echo "用法: sh scripts/fetch-public-assets.sh [--force]" >&2
    exit 2
fi

if ! command -v curl >/dev/null 2>&1; then
    echo "需要 curl 来下载公开资产。" >&2
    exit 1
fi

hash_file() {
    if command -v shasum >/dev/null 2>&1; then
        shasum -a 256 "$1" | awk '{print $1}'
    else
        sha256sum "$1" | awk '{print $1}'
    fi
}

fetch() {
    name=$1
    url=$2
    want=$3
    dest=$4
    if [ -f "$dest" ]; then
        got=$(hash_file "$dest")
        if [ "$got" = "$want" ]; then
            echo "[OK] 已存在且校验通过: $name"
            return 0
        fi
        if [ "$FORCE" -ne 1 ]; then
            echo "[!] 已存在但哈希不符: $dest" >&2
            echo "    期望 $want" >&2
            echo "    实际 $got" >&2
            echo "    确认来源后可用 --force 重新下载。" >&2
            return 1
        fi
    fi
    tmp="$dest.part"
    rm -f "$tmp"
    echo "下载 $name ..."
    if ! curl -fL --retry 3 --retry-delay 2 --connect-timeout 20 -o "$tmp" "$url"; then
        rm -f "$tmp"
        echo "下载失败: $url" >&2
        echo "提示: GitHub 访问慢时可先配置代理/换网络；也可手动下载到 $dest。" >&2
        return 1
    fi
    got=$(hash_file "$tmp")
    if [ "$got" != "$want" ]; then
        rm -f "$tmp"
        echo "[!] 下载内容哈希不符: $name" >&2
        echo "    期望 $want" >&2
        echo "    实际 $got" >&2
        return 1
    fi
    mv "$tmp" "$dest"
    echo "[OK] $name"
}

fetch "Shark-en 2.6.10 APK" \
    "https://github.com/kpgc10kai/Shark-en/releases/download/Shark-en_2.6.10/Shark-en_2.6.10.apk" \
    "ca823a983524d80b9f621022fd385aba7250f8ba75cc5650baccbad71354d800" \
    "$APK_DIR/Shark-en_2.6.10.apk" || exit 1

fetch "KernelSU v3.3.2 official APK" \
    "https://github.com/tiann/KernelSU/releases/download/v3.3.2/KernelSU_v3.3.2_32767-release.apk" \
    "6ec8cf9be90b88328e9298702b43be42c1d12f8843c34dddf8de6bee38115790" \
    "$APK_DIR/KernelSU_v3.3.2_official.apk" || exit 1

fetch "onepluspad-2pro-macos installer.img v0.17.0" \
    "https://github.com/yzddmr6/onepluspad-2pro-macos/releases/download/v0.17.0/installer.img" \
    "30804b06abff8f947917b42bd3ba2e463432eb538325463b142e6bd08b38f8d9" \
    "$IMG_DIR/installer_v0.17.0.img" || exit 1

echo
echo "公开资产已就绪。下一步："
echo "  adb install -r assets/apk/Shark-en_2.6.10.apk"
echo "  adb install -r assets/apk/KernelSU_v3.3.2_official.apk"
echo "闭源资产（工程 ABL、原版/修复版 exe、官方 Shark 等）需自备：见 PRIVATE_ASSETS.md"

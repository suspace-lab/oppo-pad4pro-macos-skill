#!/bin/sh
# Backup OPD2409 abl_a/abl_b and, with --write, flash the engineering abl_ubl.img.
# Default mode is READ-ONLY backup. Writes only when --write is given.
set -u

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
ADB="${ADB:-adb}"
if command -v "$ADB" >/dev/null 2>&1; then
    ADB=$(command -v "$ADB")
else
    ADB="$HOME/Library/Android/sdk/platform-tools/adb"
fi
IMAGE="${ABL_IMAGE:-$SCRIPT_DIR/../assets/img/abl_ubl.img}"
EXPECTED_SHA="2ecda4c71c893b27863aade8c74d273720a94ef0b89188dc9cb4d313ccf20a72"
WRITE=0
REBOOT=0

for arg in "$@"; do
    case "$arg" in
        --write) WRITE=1 ;;
        --reboot) REBOOT=1 ;;
        -h|--help)
            echo "用法: sh scripts/flash-abl.sh [--write] [--reboot]"
            echo "  默认: 只备份当前 abl_a / abl_b，不写任何分区"
            echo "  --write: 备份后把工程 abl_ubl.img 写入 abl_a 和 abl_b，并逐槽回读校验"
            echo "  --reboot: 写完/备份后执行 adb reboot bootloader（仅配合 --write 使用）"
            exit 0
            ;;
        *) echo "未知参数: $arg" >&2; exit 2 ;;
    esac
done
if [ "$REBOOT" -eq 1 ] && [ "$WRITE" -ne 1 ]; then
    echo "--reboot 只能和 --write 一起使用" >&2
    exit 2
fi
if [ ! -x "$ADB" ]; then
    echo "找不到 adb；请安装 platform-tools 或设置 ADB=/path/to/adb" >&2
    exit 1
fi

hash_file() {
    if command -v shasum >/dev/null 2>&1; then
        shasum -a 256 "$1" | awk '{print $1}'
    else
        sha256sum "$1" | awk '{print $1}'
    fi
}

online=0
for _ in $(seq 1 20); do
    if [ "$("$ADB" get-state 2>/dev/null | tr -d '\r')" = "device" ]; then online=1; break; fi
    sleep 1
done
if [ "$online" -ne 1 ]; then
    echo "adb 没有看到设备（需要平板在 Android、USB 调试已授权）" >&2
    exit 1
fi

model=$("$ADB" shell getprop ro.product.model 2>/dev/null | tr -d '\r')
if [ "$model" != "OPD2409" ]; then
    echo "本脚本只针对 OPD2409（当前: ${model:-unknown}）。其他型号的 ABL 不可混用。" >&2
    exit 1
fi
if ! "$ADB" shell "su -c id" 2>/dev/null | grep -q 'uid=0(root)'; then
    echo "当前没有临时 root。请先运行 scripts/get-temp-su.sh（macOS），或在 Windows 上用修复版工具取得 root。" >&2
    exit 1
fi
echo "设备: $model，临时 root 已就绪"

for slot in abl_a abl_b; do
    size=$("$ADB" shell "su -c 'blockdev --getsize64 /dev/block/by-name/$slot'" 2>/dev/null | tr -d '\r')
    if [ "$size" != "1048576" ]; then
        echo "分区 $slot 大小异常（$size，应为 1048576），已中止，未写盘。" >&2
        exit 1
    fi
done

stamp=$(date +%Y%m%d_%H%M%S)
mkdir -p "${BACKUP_DIR:-$PWD}"
bdir="${BACKUP_DIR:-$PWD}/abl-backup-$stamp"
mkdir -p "$bdir"
echo "备份当前 ABL -> $bdir"
for slot in abl_a abl_b; do
    "$ADB" exec-out "su -c 'dd if=/dev/block/by-name/$slot bs=4096 2>/dev/null'" > "$bdir/$slot.img"
    bytes=$(wc -c < "$bdir/$slot.img" | tr -d ' ')
    if [ "$bytes" != "1048576" ]; then
        echo "$slot 备份大小异常（$bytes），已中止，未写盘。" >&2
        exit 1
    fi
    echo "  $slot.img  sha256=$(hash_file "$bdir/$slot.img")"
done
{
    echo "device=OPD2409"
    echo "timestamp=$stamp"
    echo "bootloader_locked=$("$ADB" shell getprop ro.boot.flash.locked 2>/dev/null | tr -d '\r')"
    echo "verifiedbootstate=$("$ADB" shell getprop ro.boot.verifiedbootstate 2>/dev/null | tr -d '\r')"
    echo "abl_a_sha256=$(hash_file "$bdir/abl_a.img")"
    echo "abl_b_sha256=$(hash_file "$bdir/abl_b.img")"
} > "$bdir/manifest.txt"

if [ "$WRITE" -ne 1 ]; then
    echo "只读备份完成；没有写任何分区。"
    echo "确认数据已备份并同意解锁后，运行: sh scripts/flash-abl.sh --write"
    exit 0
fi

if [ ! -f "$IMAGE" ]; then
    echo "找不到工程 ABL 镜像: $IMAGE" >&2
    exit 1
fi
want=$(hash_file "$IMAGE")
if [ "$want" != "$EXPECTED_SHA" ]; then
    echo "工程 ABL 哈希不符（期望 $EXPECTED_SHA，实际 $want），拒绝刷写。" >&2
    exit 1
fi
echo "工程 ABL 校验通过: $want"

remote=/data/local/tmp/abl_ubl.img
"$ADB" push "$IMAGE" "$remote" >/dev/null || { echo "推送工程 ABL 失败" >&2; exit 1; }
"$ADB" shell "su -c 'chmod 644 $remote; sha256sum $remote'" 2>/dev/null | grep -q "$want" || {
    echo "平板上工程 ABL 哈希不符，已中止" >&2; exit 1;
}
for slot in abl_a abl_b; do
    echo "写入 $slot ..."
    out=$("$ADB" shell "su -c 'sync; dd if=$remote of=/dev/block/by-name/$slot bs=4096 2>&1 && sync && echo DD_DONE'" 2>&1)
    if ! printf '%s' "$out" | grep -q 'DD_DONE'; then
        echo "$slot 写入失败；原始备份在 $bdir" >&2
        exit 1
    fi
    got=$("$ADB" shell "su -c 'sha256sum /dev/block/by-name/$slot'" 2>/dev/null | awk '{print $1}')
    if [ "$got" != "$want" ]; then
        echo "$slot 回读哈希不符（got=$got）；原始备份在 $bdir" >&2
        exit 1
    fi
    echo "  $slot 回读校验通过"
done
"$ADB" shell "su -c 'rm -f $remote'" >/dev/null 2>&1 || true
echo "abl_a / abl_b 工程 ABL 写入并校验完成。"
if [ "$REBOOT" -eq 1 ]; then
    echo "重启到 bootloader；随后运行 fastboot devices，并确认 unlocked/current-slot。"
    "$ADB" reboot bootloader
else
    echo "下一步: adb reboot bootloader，然后在 Mac/PC 上运行 fastboot devices 和 fastboot flashing unlock。"
fi

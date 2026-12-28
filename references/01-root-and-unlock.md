# 01 临时 root、修复强解工具、解锁 Bootloader

适用：OPD2409，ColorOS 16 / Android 16，内核 `6.6.118-android15-8-gc4127a25dcf3-ab15863337-4k`。其他内核不要套用 `abl_ubl.img` 或本流程的精确哈希。

## 1. 先理解原工具和失败原因

原版 `欧加真8E强解.exe` 是 PyInstaller(Python 3.12) GUI，内置：

- `resources/base.apk`：官方 Shark `com.shark.kty` 2.6.26（versionCode 129）
- `resources/KernelSU.apk`：KernelSU v3.3.1（versionCode 32680）
- `resources/abl_ubl.img`：1 MiB 工程 ABL
- Windows 版 adb/fastboot

它的流程是：安装 Shark 和 KernelSU → 等用户在 Shark 中完成临时 root 并在 KernelSU 中给 Shell 授权 → 校验 `su -c 'id'` → 备份 `abl_a/abl_b` → `dd` 写入工程 ABL 到两个槽 → 重启 fastboot → `fastboot flashing unlock`。

实测中 Shark 应用会自动更新到 2.6.35、KernelSU 会更新到 v3.3.2，原 exe 内置的 2.6.26/3.3.1 会与已安装版本对不上。官方 Shark 2.6.35 在本机多次失败，但日志显示：

```text
PROBE_KERNEL=6.6.118-android15-8-gc4127a25dcf3-ab15863337-4k
PROBE_TRACE=yes
PROBE_OK
[ids] page_alloc=275 page_free=273 pairs=1029 votes=1026
[calib] timers=512
[+] stage fake_cred ...          # 有时成功
[-] plant1 burst missed (free_cpu=7 theft=-1); holding zombie
FAIL=selinux REASON=selinux      # 也可能是 fake-cred / fake-uid / cred
exploit exit=13
```

这不是机型不支持、内核不匹配或 trace 通道没开（`PROBE_OK`、page event 计数正常）。这是 CVE-2026-98260 的页回收竞态：多次尝试分别卡在不同阶段。官方手册中“`EXIT=13` 是 page event ids not found”的说明只对应另一种日志；本例 page id 正常，退出码 13 是 plant 失败的通用退出码。

**修复思路**：替换为有源码、针对 6.6.118 启用 reliability 模式的 **Shark-en 2.6.10**（`com.shark.kty`，GPL-3.0，上游同包名但签名不同），并把内核版本升级后的兼容问题处理好：修复版 exe 内置的 KernelSU 换成设备上现有的官方 3.3.2，避免 `pm install -r` 降级失败。

> 公开仓库版：本节列出的 exe、官方 Shark APK、工程/原厂 ABL 不随仓库分发；获取渠道（原工具作者渠道、提取方法、官方 Shark release、自己设备备份）见 `SKILL.md` 的“闭源/需自备资产从哪里获取”和根目录 `PRIVATE_ASSETS.md`。

## 2. 文件和签名

| 文件 | 版本 | 说明 |
| --- | --- | --- |
| `assets/apk/Shark-en_2.6.10.apk` | 2.6.10（20610） | 替代官方 Shark；实测一次点击越狱成功 |
| `assets/apk/KernelSU_v3.3.2_official.apk` | v3.3.2（32767） | 从成功设备拉取的官方签名 APK，与内置 3.3.1 同签名 |
| `assets/apk/Shark_official_2.6.35.apk` | 2.6.35（138） | 回滚用；与 Shark-en 签名不同 |
| `assets/exe/oplus8e-unlock-SharkEn-fixed.exe` | 原版 1.0.0 的重打包 | 只替换了上述两个 resource；其他 1069 个归档条目未改 |
| `assets/exe/oplus8e-unlock-original.exe` | 原始 | 52 MB，供重打包/对比，不覆盖用户原文件 |

签名差异（`apksigner verify --print-certs`）：

- 官方 Shark：`CN=PYB110 OneClick Tool`，SHA-256 `1e1df9ce…`
- Shark-en：`CN=Shark-en Stable`，SHA-256 `6fdce1b1…`

Android 不允许同包名、不同签名的应用互相覆盖。**换用 Shark-en 前必须先卸载官方 Shark（`adb uninstall com.shark.kty`）**，这会清掉 Shark 的授权/设置/历史；官方 Shark 2.6.35 APK 在本包 `assets/apk/` 中可回滚。内核侧首次装 Shark-en 时可以保留已安装的官方 KernelSU 3.3.2；若已被清掉，就安装本包里的 3.3.2 APK。

## 3. Windows 修复版 exe

包内 exe 使用 ASCII 文件名，避免跨系统解压中文名乱码：`oplus8e-unlock-SharkEn-fixed.exe`（修复版）、`oplus8e-unlock-original.exe`（原版，原中文名 `欧加真8E强解.exe`）。

1. 在原来的 Windows 环境（或能 USB 直通到平板的 Windows 虚拟机）关闭原强解工具。
2. 卸载旧 Shark：`adb uninstall com.shark.kty`。若设备上还是 KernelSU 3.3.1 或更早，保留即可，修复版会装 3.3.2。
3. 运行 `assets/exe/oplus8e-unlock-SharkEn-fixed.exe`。
4. 工具提示“提权与 Shell 授权”时，打开平板上的 **Shark-en**，确认首页显示“已授权”，点“一键越狱”；成功后 KernelSU 会自动弹出/可打开。
5. 若 `adb shell "su -c 'id'"` 已返回 `uid=0(root)`（实测如此，`--allow-shell` 已生效），无需再手动授权；否则在 KernelSU 中给 `com.android.shell` 授予 root，再点工具上的“已授权”。
6. 后续工具会自行校验 root、备份 ABL、写入 `abl_ubl.img` 并执行解锁。**解锁会清空数据。**

> 如果平板之后又做了 ColorOS 全量安装，Shark-en/KernelSU 可能被卸载，活动槽 ABL 也可能恢复原厂；这时先按第 4 节重新取临时 root，并按 `02-slot-a-and-firmware.md` 重新写入工程 ABL。

## 4. macOS / 任意 adb 主机手动取临时 root

前提：平板在 Android、USB 调试已授权、Shark-en 与 KernelSU 已安装。

```sh
# 1) 只做一次；若已经安装可跳过
adb install -r assets/apk/Shark-en_2.6.10.apk
adb install -r assets/apk/KernelSU_v3.3.2_official.apk

# 2) 在有线 ADB 下启动 Shark Shell（不需要无线调试）
sh scripts/activate-shark-en.sh

# 3) 自动打开 Shark-en、点“一键越狱”并等待 su（macOS 可执行）
sh scripts/get-temp-su.sh

# 4) 成功判据
adb shell "su -c 'id'"
# 期望: uid=0(root) ... context=u:r:ksu:s0
adb shell 'getenforce; grep -i kernelsu /proc/modules'
# 期望: Enforcing；kernelsu ... - Live ...
```

说明：

- `get-temp-su.sh` 会通过 `uiautomator dump` 找到“一键越狱”按钮（必要时先点“首页”），点击后轮询 40 秒。它不写盘、不重启、不解锁。
- `activate-shark-en.sh` 直接以 `shell`（uid 2000）执行 `app_process com.shark.kty.shell.ShellServer`；Shark-en 首页会显示“Shizuku 已授权”。这是 Shark-en README 的 wired-ADB 方式。
- 若界面显示“Wireless ADB 未授权”，先确认 `pidof shark_shell` 有输出且 Shark-en 在前台；USB 线要连电脑，屏幕保持解锁。
- 成功后 Shark-en 首页按钮会从“一键越狱”变为“校验 / 再次越狱”，KernelSU 自动打开并显示“工作中 [越狱模式]”。
- 本次成功的 Shark-en 日志在 `assets/logs/shark-en-success.log`，关键标记：`LATE_LOAD_RC=0`、`MODULE_LOADED`、`SU_ID_RC=0`、`DONE`、`exploit exit=0`、`KernelSU module loaded`。
- 临时 root 重启后失效，且 **不会保留** 在 kernel 里；需要时重复运行 `get-temp-su.sh`。失败时建议重启一次再试，不要在同一启动里反复盲试，也不要手工 kill 其 holder 进程。

## 5. 备份并写入工程 ABL

**只在用户确认已备份、并明确同意解锁后执行。**

```sh
# 先只读备份当前两个 ABL 槽（不写盘）
sh scripts/flash-abl.sh

# 确认备份目录/哈希；随后写入工程 ABL 并重启到 bootloader
sh scripts/flash-abl.sh --write --reboot
```

`flash-abl.sh` 做以下检查：设备为 OPD2409、有临时 root、两个分区各 1,048,576 字节、工程镜像 SHA-256 必须是：

```text
2ecda4c71c893b27863aade8c74d273720a94ef0b89188dc9cb4d313ccf20a72  assets/img/abl_ubl.img
```

它先把当前 `abl_a/abl_b` 拉回备份目录，再逐个槽 `dd bs=4096` 写入，写后用 `sha256sum /dev/block/by-name/abl_*` 回读验证。若任何步骤失败，脚本停止，原分区备份位置会打印出来。不要把 `--write` 用于其他镜像。

手工等价命令（供排错）：

```sh
adb push assets/img/abl_ubl.img /data/local/tmp/abl_ubl.img
adb shell "su -c 'chmod 644 /data/local/tmp/abl_ubl.img; sha256sum /data/local/tmp/abl_ubl.img'"
adb shell "su -c 'sync; dd if=/data/local/tmp/abl_ubl.img of=/dev/block/by-name/abl_a bs=4096 2>&1; sync'"
adb reboot bootloader
```

（`abl_b` 同样写入并逐槽校验。）

## 6. fastboot 解锁

```sh
fastboot devices
# 应出现: <SERIAL>  fastboot

fastboot -s <SERIAL> getvar unlocked
fastboot -s <SERIAL> getvar current-slot
fastboot -s <SERIAL> getvar is-userspace

fastboot -s <SERIAL> flashing unlock
```

本机实测：解锁命令返回 `OKAY [ 0.025s]`，但紧接着 `getvar unlocked` 仍是 `no`；这是**等待平板上的确认**。屏幕出现确认后，用音量键选择 `UNLOCK` / `Unlock the bootloader`，按电源键确认。之后设备会清除数据并自动重启。

解锁成功判据（Android 内）：

```sh
adb shell 'getprop ro.boot.flash.locked; getprop ro.boot.verifiedbootstate; getprop ro.boot.vbmeta.device_state'
# 0 / orange / unlocked
```

若解锁后启动到 Android 的 `current-slot` 是 `b`，这很常见：不要 `fastboot --set-active=a`，按下一份文档先本地安装同版本全量包切到 A，再处理 ABL/安装 macOS。

## 7. fastboot 菜单与识别问题

开机/重启到 bootloader 后屏幕可能出现：

```text
START
Press volume key to select, and press power key to select.
FastBoot Mode
PRODUCT_NAME - sun
...
SECURE BOOT - yes
DEVICE STATE - locked / unlocked
```

- 这是正常启动菜单，**没有单独的 “Fastboot” 项**；只有 START / RECOVERY MODE / POWER OFF。不要选 Recovery/Power off。
- 在 Android 里执行 `adb reboot bootloader` 后，主机应能通过 `fastboot devices` 识别。**先排除线材**：本机最终确认，一条标称 **5 Gbps 的 USB-C 线**在 Android/ADB 下工作正常，但进入 fastboot 后主机完全枚举不到设备（USB 设备树里甚至没有平板）；换一根 **USB 2.0 Type-C 数据线**后，同一个 START 菜单下 `fastboot devices` 立即正常。Android 能连不能证明这条线能用于 fastboot。
- 线材排除后，再确认当前活动槽里的 ABL 确实是工程镜像（全量 OTA 会覆盖它，见下一份文档）；不要把“识别不到”当成需要修改 ABL 的理由。
- 不要试图手工改这份 ABL：它的 0x42000 字节段是高熵加密/压缩负载，另有签名/元数据，没有可读菜单分支；盲目改可能变砖。
- 本机过程中还曾遇到：全量 OTA 后活动槽 A 的工程 ABL 被原厂 ABL 覆盖；重新把工程 ABL 写入双槽后才恢复 fastboot。**这是独立于线材的第二个因素**，两者都要排除：先用已知可用的 USB 2.0 Type-C 数据线，再确认工程 ABL 在活动槽。不要通过修改 ABL 来绕过识别问题，也不要把 START 菜单当成“需要选某个选项才能进 fastboot”。

## 8. 回滚

- 临时 root：重启平板即消失。
- 官方 Shark：`adb uninstall com.shark.kty`，再 `adb install -r assets/apk/Shark_official_2.6.35.apk`。
- ABL：`assets/img/abl_stock_a.img` / `abl_stock_b.img` 是解锁前从本机读出的原厂镜像（哈希见 05 文档）。不要在已解锁/已 OTA 的设备上盲目回写这些旧镜像；仅在确有需要且有 EDL 救砖能力时使用。它们不随全量包替代品。
- Bootloader 可以重新锁定，但可能导致设备无法启动/数据不可解密；本技能不提供回锁步骤。

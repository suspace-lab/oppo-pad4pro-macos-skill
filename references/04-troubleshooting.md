# 04 故障排查

本表只列本技能实测过或上游文档明确写出的情况。不要用未知镜像或自行修改分区表来“试试看”。

| 现象 | 原因/判断 | 处理 |
| --- | --- | --- |
| Shark 一键越狱显示 `PLANT_FAIL` / `exploit exit=13`，日志有 `burst missed` | CVE-2026-98260 页回收竞态。`PROBE_OK`、`[ids]` 正常；不同尝试卡在不同阶段 | 换 Shark-en 2.6.10（6.6.118 reliability 模式）；干净重启后一次尝试；失败后重启再试。不要在同一 boot 里反复硬试，不要手工 kill holder；不要把 exit=13 一律当成未支持内核 |
| `PROBE_FAIL` / 内核不支持，或 `MANAGER`/`KSUD_MISSING` | 不是本技能实测的 6.6.118 内核或被管理包缺失 | 核对完整 `uname -r`；安装 KernelSU/目标管理器；按上游文档换 profile/管理器。本技能不覆盖该分支 |
| 显示 `Shark Shell 未授权` / `Wireless ADB 未授权` | ShellServer 没起来，或设备未授权无线调试 | 用 `sh scripts/activate-shark-en.sh` 走有线 ADB；确认 `pidof shark_shell`；解锁屏幕后重开 Shark-en。在 Mac 上可直接跑 `scripts/get-temp-su.sh` |
| `adb shell "su -c 'id'"` 没有 uid=0 | 尚未成功越狱；或设备重启后临时 root 失效；或解锁后 APK 被清掉 | 先确认 `pm list packages | grep -E 'shark|kernelsu'`；必要时安装两个 APK；运行 `get-temp-su.sh`；成功后看 Shark-en 历史日志是否出现 `DONE`/`SU_ID_RC=0` |
| `pm install -r` 报 `INSTALL_FAILED_UPDATE_INCOMPATIBLE` | 官方 Shark 与 Shark-en 包名相同但签名不同 | 先 `adb uninstall com.shark.kty`，再安装 Shark-en；卸载会清 Shark 的授权/历史 |
| `KernelSU 安装失败` / `INSTALL_FAILED_VERSION_DOWNGRADE` | exe 内置 KernelSU v3.3.1，设备已有 v3.3.2 | 使用修复版（内置同签名 3.3.2 的 APK），或先卸载设备上的 KernelSU 再运行原版/手动安装 |
| 旧 Shark 更新到 2.6.35 后无法用原 exe 再装 | 原 exe 内置 2.6.26，降级被拒 | 同样先卸载旧 Shark；再安装 Shark-en 或由修复版安装 |
| `fastboot devices` 空；屏幕是 START/Recovery/Power off 菜单 | 这个菜单本身没有单独的 Fastboot 项；主机没枚举到 fastboot。**本机最终实测的首要原因是线材：标称 5 Gbps 的 USB-C 线在 Android/ADB 下正常，但 fastboot 模式下主机完全枚举不到设备；换 USB 2.0 Type-C 数据线后立即恢复。**另一个独立原因是全量 OTA 覆盖了活动槽的工程 ABL；USB 端口/主机也可能有影响 | 先换一根已知可用的 **USB 2.0 Type-C 数据线**（直连平板，优先于换端口/怀疑 ABL），并确认 Android 能连不代表 fastboot 能用；若已解锁且工程 ABL 被全量包覆盖，再重跑 `flash-abl.sh --write --reboot`（见 02）。不要在 START 菜单里选 Start/Recovery/Power off；不要手工改 ABL |
| `fastboot flashing unlock` 返回 `OKAY`，但 `getvar unlocked` 仍是 `no` | 正在等待平板确认；或用户没确认 | 看平板屏幕，音量键选 `UNLOCK` / `Unlock the bootloader`，按电源键；之后会清数据重启。再查 `ro.boot.flash.locked=0`、`verifiedbootstate=orange`、`vbmeta.device_state=unlocked` |
| `getvar current-slot` 是 `b`，或安装器报 `Only active slot A is supported` | 当前活动槽 B | **不要** `fastboot --set-active=a`；按 02 在 Android 本地安装同版本全量包，待 `_a` 后继续 |
| 本地安装按钮灰色/选不了包 | 未开开发者选项、网络/权限状态、选错文件（解压后的文件） | 按 02 开启开发者选项并联网重试；选择完整 ZIP 原文件 |
| 全量 OTA 进度长时间 0.0% | 在计算/校验大包；本机前约 1 分钟如此 | 等；不要断电。若报错或超过 15 分钟无进展，再看磁盘空间/包哈希/系统日志 |
| 全量 OTA 后 `fastboot` 又不见 | 全量包覆盖活动槽的 ABL 为原厂 | 见 02 第 7 步：重新取 temp root、`flash-abl.sh --write --reboot`；无需回锁/重新解锁 |
| macOS 安装器下载很慢/0% | 先下 GitHub 的 installer.img + 预构建包；本机 35～55 KB/s；之后 Apple 约 4.8 MB/s | 先等待并区分阶段；不要直接关机。持续不可接受时按 03 用网络/代理；代理仅代理 GitHub 时 Apple 才保持直连速度 |
| 安装器重启后平板没有 ADB | 正常：安装环境没有 ADB；电脑侧只剩 USB 串口 | 用平板触屏；需要日志用 `/dev/cu.usbmodem<SERIAL>1` 串口（见 03） |
| 重启进 Android、没有 macOS 菜单 | 可能仍在 B 槽，或 `boot_a` 未标记成功/未写入，或安装器被中断 | 查 `slot_suffix`、`current-slot`、安装器 `state.json`；不要自己刷 boot_a；重新 `fastboot boot installer.img` 走恢复/续跑，按上游文档处理 |
| 安装后无法进 macOS/菜单 | 连续启动失败、分区表/boot_a 状态问题 | 按上游 FAQ：重新进 fastboot、`fastboot boot installer.img` 选“重装 macOS/恢复 Android”；保留 `EFI/erhai-installer/install.log` 提 issue。不要盲目回锁 |
| 安装中途终端/电脑断开 | 不影响平板安装；串口日志可能断开 | 保持充电器与 Wi‑Fi；重新启动后可用仪表/串口观察；仍在安装的不要拔电 |

## 关键数据点（排错时先确认）

```text
ro.product.model            OPD2409
ro.product.device           OP615CL1
ro.boot.prjname             24924
完整包版本                  OPD2409_16.0.10.600(CN01)
完整包 OTA ID               OPD2409_11.C.35_1350_202609120015
内核                        6.6.118-android15-8-gc4127a25dcf3-ab15863337-4k
工程 ABL SHA-256            2ecda4c71c893b27863aade8c74d273720a94ef0b89188dc9cb4d313ccf20a72
installer.img v0.17.0 SHA   30804b06abff8f947917b42bd3ba2e463432eb538325463b142e6bd08b38f8d9
```

`fastboot getvar` 的结果输出在 stderr，管道或重定向时记得 `2>&1`。

## 分阶段检查点

1. **提权后**：`su -c id` 出现 `uid=0`；SELinux 为 Enforcing、`kernelsu` 模块 Live。
2. **解锁后**：`ro.boot.flash.locked=0`、`verifiedbootstate=orange`、`vbmeta.device_state=unlocked`。
3. **切槽后**：`ro.boot.slot_suffix=_a`；`fastboot` 三项为 `unlocked: yes`、`current-slot: a`、`is-userspace: no`。
4. **启动安装器后**：`fastboot boot` 返回 `OKAY`；平板出现触控安装界面；不再有 ADB。
5. **安装完成**：平板重启进 macOS；`sw_vers` 预期 27.3.1 / 26C91；启动菜单/Android 是否保留符合所选布局。

任何一步不符合时，停在当前步骤处理；不要用回锁、手工擦 `boot_a`、改分区表或未知 ABL 来“修”。

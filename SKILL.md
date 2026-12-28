---
name: oppo-pad4pro-macos
description: 在 OPPO Pad 4 Pro（OPD2409，骁龙 8 Elite）上解锁 Bootloader 并安装原生 macOS。Use when the user asks to unlock or root OPD2409, repair 欧加真8E强解 / Shark, switch A/B slots, install the ColorOS full OTA, or install onepluspad-2pro-macos on OPPO Pad 4 Pro.
whenToUse: 用户要在一加/OPPO 8 Elite 平板（尤其是 OPD2409）上做免授权临时 root、Bootloader 解锁、A/B 槽切换或原生 macOS 安装/排障。OPD2413、OPD2415 未在本技能中实测，只能参考上游文档。
---

# OPPO Pad 4 Pro（OPD2409）解锁并安装 macOS

这是从一次真机全过程沉淀出的技能。实测环境：OPPO Pad 4 Pro（OPD2409，项目 24924）、16 GB 内存、512 GB 存储、ColorOS 16 / Android 16，版本 `OPD2409_16.0.10.600(CN01)`、OTA `OPD2409_11.C.35_1350_202609120015`，内核 `6.6.118-android15-8-gc4127a25dcf3-ab15863337-4k`。其他固件/机型不要照搬地址或镜像。

> **公开仓库版说明**：本仓库不包含再分发许可不明的闭源二进制。公开组件用 `sh scripts/fetch-public-assets.sh` 下载（Shark-en 2.6.10、KernelSU v3.3.2、installer.img v0.17.0）；`assets/exe/`、`assets/img/abl_ubl.img` 等自备文件见根目录 `PRIVATE_ASSETS.md`。其余流程与实测版本一致。

## 硬性规则（先看）

- **会清数据**：解锁、ColorOS 本地全量安装、macOS 安装都会清空平板。没有明确“已备份，可以继续”之前只做只读检查。
- **不要回锁 Bootloader**，不要在装好 macOS 后接收 ColorOS 更新；含 Android 的布局装好后也不要再装 ColorOS 更新。解锁前不要升级到 ColorOS 17（上游文档指出它可能让 bootloader fastboot 不可用）。
- **不要手工改分区表，不要 `fastboot --set-active=a`**。活动槽为 B 时的唯一文档化路线，是先在 B 槽原厂 Android 上本地安装同版本完整包，让系统写 A 并切到 A。
- **不要修改或盲刷 ABL**。只在 `scripts/flash-abl.sh` 校验了精确 SHA-256 后写入 `assets/img/abl_ubl.img`。不要使用其他来源的 ABL。
- **全量 OTA 会覆盖活动槽的工程 ABL**。切到 A 并确认能启动后，必须重新写入工程 ABL，否则可能出现主机识别不到 fastboot 或 `fastboot boot` 不可用。详见 [A 槽与全量包](references/02-slot-a-and-firmware.md)。
- **Android 能识别不等于 fastboot 线材可用**：本机最终实测，一条标称 5 Gbps 的 USB-C 线在 Android/ADB 下正常，但进入 fastboot 后主机完全枚举不到设备；换一根 USB 2.0 Type-C 数据线后，同一个 START 菜单下 `fastboot devices` 恢复正常。遇到 fastboot 不识别，先换已知可用的 USB 2.0 数据线，再检查工程 ABL 和端口。
- **Shark-en 是社区分支，不是官方 Shark**。它和官方 Shark 同为 `com.shark.kty`，但签名不同，不能直接覆盖安装；两者都只提供临时 root，重启即失效，漏洞利用仍有内核 panic、重启或数据损坏风险。
- **不要手改 ABL、不可信来源的镜像或来源不明的 APK**。本包里的第三方文件哈希见 [校验与证据](references/05-evidence.md)。
- 只在**用户明确请求**下执行写入/解锁/全量包等动作；每一步都先读当前状态再操作。

## 最短流程

1. 读设备状态：确认 `adb` 在线、型号 `OPD2409`、Android 版本、当前槽、Bootloader 状态。
2. **先备份**；确认已备份后再继续。
3. 取得临时 root：
   - macOS 直接运行 `sh scripts/get-temp-su.sh`（脚本自动启动 Shark Shell、打开 Shark-en 并点“一键越狱”）。
   - 其他主机（Windows）安装 `assets/apk/Shark-en_2.6.10.apk` 和 `assets/apk/KernelSU_v3.3.2_official.apk`，用 `sh scripts/activate-shark-en.sh` 等价的有线 ADB 方式启动 ShellServer，再点“一键越狱”。也可用修复版 exe 完成初始化（Windows）。
   - 成功判据：`adb shell "su -c 'id'"` 返回 `uid=0(root)`；临时 root 重启即失效。
4. 解锁：先用 `sh scripts/flash-abl.sh` 只读备份当前 `abl_a/abl_b`；确认后再运行 `sh scripts/flash-abl.sh --write --reboot`，等 `fastboot devices` 出现；读 `getvar unlocked/current-slot/is-userspace`，执行 `fastboot flashing unlock`（若 `fastboot devices` 为空，先按硬性规则换 USB 2.0 Type-C 数据线）。命令返回 `OKAY` 后还可能需要**在平板上用音量键选择 Unlock、电源键确认**。完成后核对 `ro.boot.flash.locked=0`、`ro.boot.verifiedbootstate=orange`、`ro.boot.vbmeta.device_state=unlocked`。
5. 若 `current-slot` 是 **b**：按 [A 槽与全量包](references/02-slot-a-and-firmware.md) 在 Android 中“设置 → 软件更新 → 更多选项 → 本地安装”相同版本的全量包，重启后确认 `ro.boot.slot_suffix=_a`。**不要用 `fastboot --set-active=a`**。若在解锁前已位于 A，可跳过本地安装。
6. 再次确认 A 槽内的工程 ABL 没有被全量包覆盖（[A 槽与全量包](references/02-slot-a-and-firmware.md)）；必要时重跑 `scripts/flash-abl.sh --write --reboot`。确认 fastboot 三件事：`unlocked: yes`、`current-slot: a`、`is-userspace: no`。
7. 启动 macOS 安装环境：`fastboot -s <SERIAL> boot assets/img/installer_v0.17.0.img`。之后是平板触屏向导：语言/地区、布局、管理员、Wi‑Fi、确认、按住 2 秒开始。步骤与下载排障见 [macOS 安装环境](references/03-macos-installer.md)。
8. 安装完成后重启进入 macOS；在平板的“终端”运行 `sw_vers` 验证（本版本预期 macOS 27.3.1、Build 26C91），并确认启动项/Android 是否保留。若用了默认账户 `erhai / yzddmr6`，首次登录后修改密码。

## 闭源/需自备资产从哪里获取

以下资产因许可/再分发原因不在本仓库。公开仓库版请按下表自备，放置路径和校验命令见根目录 [PRIVATE_ASSETS.md](PRIVATE_ASSETS.md)。

| 资产 | 从哪里获取 | 校验/说明 |
| --- | --- | --- |
| 原版 `欧加真8E强解.exe`（8e秒解锁） | 公开仓库不托管。原工具内置的“关于”文本标注了作者 QQ `3937433501`、交流 Q 群 `1106590769`（仅转述工具内信息，未独立核实）；也可向最初分享给你该工具的人索取。 | SHA-256 `13ca44553ae9154a4b8c8ebd892368212eaced7e355e0564b794edd26acf1f84`。只从你信任的来源获取；文件名可能不同。 |
| 修复版 exe | 不需要下载：用你自备的原版 exe + 本仓库 `fetch-public-assets.sh` 下载的 Shark-en/KernelSU APK，运行 `scripts/repack_carchive.py` 在本地重建。 | 产物应为 `95362c376c0583a9f433550425abee5b4cab69d1676c69e33b241bf47ff02f03`；步骤见 `PRIVATE_ASSETS.md`。 |
| 工程 ABL `abl_ubl.img` | 没有独立发布页；来源是原版 exe 内的 `resources\abl_ubl.img`。合法取得原版 exe 后用 `scripts/extract-carchive.py` 提取（命令见 `PRIVATE_ASSETS.md`）。 | 必须是 SHA-256 `2ecda4c71c893b27863aade8c74d273720a94ef0b89188dc9cb4d313ccf20a72`；`flash-abl.sh` 会拒绝不符的镜像。**拿不到原版工具就无法取得该 ABL，不能用其他机型/来源替代。** |
| 官方 Shark 2.6.35（可选回滚） | 上游只发二进制、源码仓库已移除：[GitHub Yunnijian/Shark-Releases v2.6.35](https://github.com/Yunnijian/Shark-Releases/releases/tag/v2.6.35) 的 `Shark-v2.6.35.apk`，或 [Gitee puci1/Shark releases](https://gitee.com/puci1/Shark/releases)。 | 已从 GitHub 官方 release 下载并核对 SHA-256 `78ab80d704bd1caafce0af38e87877f3c83b010e9d9c4385b024ba1313cb2d7c`，与设备上自动更新到的 2.6.35 一致。可选，不是本流程的提权版本。 |
| 原厂 ABL 备份 `abl_stock_a/b.img` | 不是下载项：必须在**自己的设备、解锁前**只读备份；`sh scripts/flash-abl.sh` 默认模式即备份当前 `abl_a/abl_b`。 | 别人的备份不能用于你的设备或其他固件；自己没备份过就不能事后从别人那里“补回”你的原始备份。 |
| OPD2409 C.35 全量包 | [欧加真 ROM 下载站](https://yun.daxiaamu.com/OPPO_Roms/OPPO%20Pad%204%20Pro/ColorOS%20OPD2409_16.0.10.600(CN01)%20C.35/)（夸克/迅雷/百度网盘）或 [ONFIX](http://onfix.cn/rom/1064772)。 | 必须 `OPD2409_16.0.10.600(CN01)` / `OPD2409_11.C.35_1350_202609120015`，8,159,700,318 字节；不要用 ColorOS 17 或其他版本。 |
| Shark-en 2.6.10、KernelSU v3.3.2、installer.img v0.17.0 | 公开资产：直接运行 `sh scripts/fetch-public-assets.sh`，从各自官方/上游 release 下载并校验。 | 不需要自备。 |
| Apple macOS 系统文件 | 安装器在平板上现场下载。 | 约 13 GiB，本仓库不提供。 |

**如果拿不到原版强解工具**：本仓库只能作为流程/排障参考与公开组件下载工具，不能独立完成首次解锁。不要从不明网盘/群文件盲下 exe 或 ABL，也不要用其他型号的 ABL。若只是更新/重装已有的 macOS，按上游项目文档操作，不需要这些解锁资产。

## 按任务找文档

| 要做什么 | 先读 |
| --- | --- |
| 修复“欧加真8E强解”/Shark 提权失败、取得临时 su、解锁 BL | [01 临时 root 与解锁](references/01-root-and-unlock.md) |
| 从 B 槽切到 A 槽、准备同版本全量包、重新写 ABL | [02 A 槽与全量包](references/02-slot-a-and-firmware.md) |
| 启动并操作 macOS 安装器、处理下载慢/代理 | [03 macOS 安装环境](references/03-macos-installer.md) |
| 报错对照、为什么这样修 | [04 故障排查](references/04-troubleshooting.md) |
| 实测环境、哈希、成功判据与证据 | [05 校验与证据](references/05-evidence.md) |
| 第三方来源与再分发注意事项 | [06 第三方组件与许可](references/06-third-party.md) |

## 资源速查

- `scripts/get-temp-su.sh`：macOS 一键重新取得临时 root，不写盘、不重启、不解锁。
- `scripts/fetch-public-assets.sh`：下载并校验公开的 Shark-en/KernelSU/installer.img（公开仓库使用）。
- `scripts/extract-carchive.py`：从自备的原版 exe 中列出/提取 `resources\abl_ubl.img` 等资源。
- `scripts/activate-shark-en.sh`：有线 ADB 启动 Shark-en 的 `ShellServer`（仅启动服务）。
- `scripts/flash-abl.sh`：默认只备份 ABL；加 `--write` 才会校验并写入工程 ABL，加 `--reboot` 进入 fastboot。
- `scripts/repack_carchive.py`：从原版 exe 重打包修复版（替换 `resources/base.apk`、`resources/KernelSU.apk`）。
- `scripts/lan_proxy_relay.py`：安装器下载 GitHub 极慢时的可选 Mac 局域网代理（GitHub 走 Clash、Apple 走物理网卡直连）；不是必需，先读 03 的适用条件。
- `assets/apk/Shark-en_2.6.10.apk`、`assets/apk/KernelSU_v3.3.2_official.apk`、`assets/apk/Shark_official_2.6.35.apk`
- `assets/exe/oplus8e-unlock-SharkEn-fixed.exe`、`assets/exe/oplus8e-unlock-original.exe`
- `assets/img/abl_ubl.img`（工程 ABL）、`assets/img/abl_stock_a.img`、`assets/img/abl_stock_b.img`（本机解锁前原厂备份）
- `assets/img/installer_v0.17.0.img`（参考项目安装环境）
- `assets/ota/`：OPD2409 C.35 全量包的元数据；**完整 7.60 GB 包未随包分发**，需按 02 的链接自行下载。

## 最小验收清单

- [ ] 写盘前已确认数据备份，用户明确同意解锁/清盘。
- [ ] 临时 root 用 `adb shell "su -c 'id'"` 验证为 `uid=0(root)`。
- [ ] 解锁后 `ro.boot.flash.locked=0`、`verifiedbootstate=orange`、`vbmeta.device_state=unlocked`；`fastboot getvar unlocked` 为 `yes`。
- [ ] `fastboot getvar current-slot` 为 `a`，且 `fastboot getvar is-userspace` 为 `no`；需要切槽时**没有**使用 `--set-active`。
- [ ] 全量 OTA 后已核对并（如被覆盖）重新写入工程 ABL，fastboot 能看到设备。
- [ ] `fastboot boot installer.img` 返回 `OKAY`；平板完成安装并重启进入 macOS。
- [ ] 在 macOS 终端核对 `sw_vers`（预期 `27.3.1` / `26C91`）与预期启动项；记录结果。

> 本技能只覆盖 OPD2409 + 上述固件/内核组合的实测路径。上游项目：<https://github.com/yzddmr6/onepluspad-2pro-macos>。全量包/固件属于 OPPO，Apple 文件由安装器现场下载，均不在本技能包内。

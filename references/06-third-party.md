# 06 第三方组件与许可

> 本公开仓库是清洁版：不提交闭源/许可不明的二进制（原版强解工具、官方 Shark APK、工程/原厂 ABL 等）。公开 APK 与 installer.img 由 `scripts/fetch-public-assets.sh` 从各自官方 release 下载；自备项见根目录 `PRIVATE_ASSETS.md`。下表列出各组件的来源/许可，便于判断。

本技能包把这次实测使用的文件原样收集在一起，方便复现和转交。它们不是同一个项目，许可与再分发条件各不相同。你不是这些第三方项目的作者；公开分享前请确认你有权再分发所包含的二进制，并保留对应许可与来源。

| 组件 | 本包文件 | 来源/版本 | 许可与注意 |
| --- | --- | --- | --- |
| Shark-en | `assets/apk/Shark-en_2.6.10.apk` | <https://github.com/kpgc10kai/Shark-en>，release 2.6.10，GPL-3.0 | 上游 Shark 的社区分支（上游 2026-11 移除了源码仓库）。许可全文：`assets/licenses/Shark-en-GPL-3.0.txt`。再分发 APK 需遵守 GPL-3.0，并保留源码获取方式 |
| KernelSU | `assets/apk/KernelSU_v3.3.2_official.apk` | <https://github.com/tiann/KernelSU>，从实测设备拉取的官方 v3.3.2 | GPL-3.0。许可全文：`assets/licenses/KernelSU-GPL-3.0.txt`。与强解工具内置的 v3.3.1 同签名 |
| 官方 Shark | `assets/apk/Shark_official_2.6.35.apk` | 上游发布：[GitHub Yunnijian/Shark-Releases v2.6.35](https://github.com/Yunnijian/Shark-Releases/releases/tag/v2.6.35) / [Gitee](https://gitee.com/puci1/Shark/releases)；SHA-256 `78ab80d7…`（本地已核对） | 作者没有在本技能中声明开源许可；仅作为可选回滚。公开仓库不托管，需自行从上游 release 下载；再分发前请确认授权 |
| 欧加真8E强解 | `assets/exe/oplus8e-unlock-original.exe`、`assets/exe/oplus8e-unlock-SharkEn-fixed.exe` | 用户提供；原始作者/许可未声明 | 第三方闭源工具；原样收录用于备份/复现，再分发前请自行确认授权。修复版只是替换了其中两个 PyInstaller 归档条目 |
| 工程 ABL | `assets/img/abl_ubl.img` | 原强解工具内置 | 无独立许可；仅适用于 OPD2409 对应环境，属于高风险固件，按原样提供，不保证可再分发。不要用于其他设备/固件 |
| 原厂 ABL 备份 | `assets/img/abl_stock_a.img`、`assets/img/abl_stock_b.img` | 实测设备解锁前只读备份 | 来自用户设备；仅用于本机回滚参考。OPPO 固件的权利不属于本技能作者 |
| macOS 安装环境 | `assets/img/installer_v0.17.0.img` | <https://github.com/yzddmr6/onepluspad-2pro-macos> release v0.17.0 | 项目原创代码 BSD-2-Clause-Patent；见 `assets/licenses/OnePlusPad2Pro-macOS-BSD-2-Clause-Patent.txt`、`OnePlusPad2Pro-macOS-NOTICE.txt` 与 `OnePlusPad2Pro-macOS-LICENSES/`。安装环境运行时自行下载 Apple 文件，不含 Apple 系统镜像 |
| OPD2409 C.35 全量包 | **未包含**（7.60 GB） | OPPO/ColorOS 官方固件，网盘/社区镜像 | OPPO 固件受其自身条款约束；请从合规来源自行下载并核对版本。本包只含元数据文本 |
| Apple macOS 系统文件 | **未包含** | 安装器从 Apple 下载（约 13 GiB） | Apple 软件许可；本技能不再分发 |
| 本技能原创文档与脚本 | `SKILL.md`、`references/`、`scripts/` | 本次实测整理 | 采用 MIT 许可：`assets/licenses/Skill-Original-MIT.txt`。第三方命令/思路按其原项目许可；`activate-shark-en.sh` 的命令来自 Shark-en README 的 wired-ADB 方式 |

## 重要声明

- 本项目与 OPPO、OnePlus、Qualcomm、Apple、KernelSU、Shark 官方均无关联，也未获其认可。
- 解锁 Bootloader、写 ABL、安装第三方系统都有变砖、失去保修、数据全部丢失的风险；仅在**你自己的设备**上操作，风险自负。
- 本技能不提供任何明示或默示担保。所有二进制按原样提供，执行前请至少核对 `checksums/SHA256SUMS` 和本包提供的 SHA-256。
- Shark-en 是社区分支，不是官方 Shark；它可能随版本更新改变行为。使用前请阅读其许可证和当前 release 说明。
- 你不应把本包中的专有二进制（官方 Shark、原版强解工具、OPPO 固件等）当作开源软件再分发；如不确定，分享时仅给出源码/发布页链接，或只分享本技能文档与脚本。

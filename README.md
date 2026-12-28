# OPPO Pad 4 Pro（OPD2409）解锁并安装原生 macOS

一次真机全过程的复盘与可复用技能：从官方 `欧加真8E强解.exe` 的 Shark 提权竞态失败，到换成 Shark-en、解锁 Bootloader、用同版本 C.35 全量包切回 A 槽、恢复被 OTA 覆盖的工程 ABL，最后用 `onepluspad-2pro-macos` 的 v0.17.0 安装器装上原生 macOS。

> **这个公开仓库是清洁版**：不直接提交再分发许可不明的原版强解工具、官方 Shark APK、OPPO 工程/原厂 ABL 等二进制。公开的 Shark-en、KernelSU、`installer.img` 用脚本从各自官方/上游 release 下载；需要自备的闭源文件与精确哈希见 [PRIVATE_ASSETS.md](PRIVATE_ASSETS.md)。项目上游：[yzddmr6/onepluspad-2pro-macos](https://github.com/yzddmr6/onepluspad-2pro-macos)。

**实测环境**：OPPO Pad 4 Pro（OPD2409，项目号 24924）、16 GB / 512 GB、ColorOS 16 / Android 16、`OPD2409_16.0.10.600(CN01)`（OTA C.35）、内核 `6.6.118-android15-8-gc4127a25dcf3-ab15863337-4k`。其他机型/固件不要照搬镜像和哈希。

## 快速开始

```sh
git clone https://github.com/suspace-lab/oppo-pad4pro-macos-skill.git
cd oppo-pad4pro-macos-skill

# 下载可公开分发的组件并校验 SHA-256（约 160 MB；需要能访问 GitHub）
sh scripts/fetch-public-assets.sh

# 若你合法持有原版「欧加真8E强解.exe」，提取工程 ABL 并放置（需自备）
python3 scripts/extract-carchive.py /path/to/欧加真8E强解.exe \
  --outdir .private/original --entry 'resources\abl_ubl.img'
mkdir -p assets/img
cp .private/original/resources/abl_ubl.img assets/img/abl_ubl.img
# 其余自备文件（修复版/原版 exe、官方 Shark、原厂 ABL 备份）见 PRIVATE_ASSETS.md

# 想在 DeepSeek Harness 中使用该技能（先准备好资产再安装，或之后重跑）
sh scripts/install-skill.sh
# 新开会话后：用 oppo-pad4pro-macos 技能帮我在 OPD2409 上……
```

不用 DSH 也可以直接阅读 [SKILL.md](SKILL.md)（主流程、硬性规则、按任务路由），细节在 `references/`。

## 实测中最有价值的几个坑

- **5 Gbps USB-C 线在 Android 正常，但 fastboot 下可能完全不被主机枚举**。本机换用一根 USB 2.0 Type-C 数据线后，同一个 START 菜单立即能被 `fastboot devices` 识别。遇到 fastboot 看不到，先换 2.0 数据线，再怀疑工程 ABL/端口。
- 官方 Shark 2.6.35 的 `PLANT_FAIL / exit=13` 不一定是内核不支持或 trace 失败；本机是 CVE-2026-98260 的页回收竞态，换 Shark-en 2.6.10 的 6.6.118 reliability 模式后一次成功。
- **活动槽是 B 时不要 `fastboot --set-active=a`**。唯一文档化路线是在 Android 的“软件更新 → 更多选项 → 本地安装”安装**同版本完整包** C.35，让系统写 A 并从 A 启动。
- **全量 OTA 会把活动槽 A 的工程 ABL 覆盖成原厂 ABL**。切到 A 后必须重新写入工程 ABL；之后才能让 fastboot 正常识别并 `fastboot boot installer.img`。
- macOS 安装器“没速度”多半卡在 GitHub 阶段（`installer.img` + 预构建包约 110 MB，本机 35～55 KB/s）；后续 Apple 阶段约 13 GiB，本机约 4.8 MB/s。不要误判或中途断电。

## 仓库内容

| 路径 | 内容 |
| --- | --- |
| `SKILL.md` | DSH 技能主文件：硬性规则、最短流程、资源路由、验收清单 |
| `references/01-root-and-unlock.md` | Shark 提权失败诊断、Shark-en、临时 root、ABL 备份/写入、解锁、线材问题 |
| `references/02-slot-a-and-firmware.md` | OPD2409 C.35 全量包、本地安装切 A、OTA 后重写工程 ABL |
| `references/03-macos-installer.md` | `installer.img`、触屏向导、下载阶段/串口排障、可选 LAN 代理、安装后验证 |
| `references/04-troubleshooting.md` | 现象 → 原因 → 处理表 |
| `references/05-evidence.md` | 实测记录、所有文件哈希、验证范围 |
| `references/06-third-party.md` | 第三方来源、许可证与再分发注意 |
| `scripts/` | 6 个实测/复用脚本 + 公开资产下载 + 自备 exe 提取脚本（见下） |
| `assets/ota/` | OPD2409 C.35 全量包的 metadata 与 payload properties（**不含 7.6 GB 整包**） |
| `assets/logs/` | Shark-en 成功日志（无序列号/个人路径） |
| `assets/licenses/` | Shark-en GPL-3.0、KernelSU GPL-3.0、参考项目 BSD-2-Clause-Patent + NOTICE/LICENSES、原创部分 MIT |
| `checksums/SHA256SUMS` | 本仓库随 Git 提交文件的 SHA-256 清单 |

脚本：

- `fetch-public-assets.sh`：下载并校验 Shark-en 2.6.10、KernelSU v3.3.2、`installer.img` v0.17.0；写入被 `.gitignore` 忽略的 `assets/apk/`、`assets/img/`。
- `get-temp-su.sh`：macOS 一键启动 Shark Shell、打开 Shark-en、点“一键越狱”并等待 `uid=0(root)`；不写盘、不重启。
- `activate-shark-en.sh`：有线 ADB 启动 Shark-en ShellServer。
- `flash-abl.sh`：默认只读备份 `abl_a/abl_b`；确认后 `--write` 校验工程 ABL 哈希并写入双槽、回读验证，`--reboot` 重启到 bootloader。
- `repack_carchive.py`：从原版 exe 重打包修复版（替换 `resources/base.apk`、`resources/KernelSU.apk`）。
- `extract-carchive.py`：从原版 exe 列出/提取 `resources\abl_ubl.img` 等资源（供合法持有者自备工程 ABL）。
- `lan_proxy_relay.py`：可选/实验性的 Mac 局域网代理，GitHub 走 Clash、Apple 走物理网卡直连；只用于 GitHub 阶段太慢时排障。
- `install-skill.sh`：复制当前目录到 `~/.dsh/skills/oppo-pad4pro-macos`。

## 不包含的东西

- 闭源/许可不明的二进制：原版与修复版强解 exe、官方 Shark 2.6.35 APK、工程 `abl_ubl.img`、原厂 ABL 备份。**每样的获取渠道和哈希已写在 [SKILL.md 的对应章节](SKILL.md) 与 [PRIVATE_ASSETS.md](PRIVATE_ASSETS.md)**：例如原版工具来自原作者的发布/交流渠道（工具内标注 QQ 群 `1106590769`），工程 ABL 从原版 exe 提取，官方 Shark 从上游 release 下载，原厂 ABL 只能从自己解锁前的设备备份。
- 7.60 GB 的 OPD2409 C.35 全量包本体（只附元数据；链接、版本和字节数见 `references/02-slot-a-and-firmware.md`）。
- Apple macOS 系统文件（安装器从 Apple 现场下载，约 13 GiB）。
- 个人截图、用户序列号、个人账户/路径。

## Releases

- [v1.0.3（清洁版）](https://github.com/suspace-lab/oppo-pad4pro-macos-skill/releases/tag/v1.0.3)：最新版本。包含技能文档、脚本、许可证、证据与校验和；不含闭源二进制，也不含需要单独下载的公开 APK/installer.img。
- 旧版本 v1.0.1 / v1.0.2 已移除。

## 许可与责任

本仓库原创文档与脚本采用 MIT 许可（[LICENSE](LICENSE)）；第三方组件（Shark-en、KernelSU、参考项目等）保留各自许可，详见 [references/06-third-party.md](references/06-third-party.md) 和 `assets/licenses/`。本仓库与 OPPO、OnePlus、Qualcomm、Apple、KernelSU、Shark 官方均无关联；解锁/ABL/全量固件/macOS 安装均有变砖、失去保修、数据全失风险，请先完整备份、仅在自有设备上操作、风险自负。

# 需要自备的闭源资产

公开仓库只分发可公开的文档、脚本和公开下载链接。以下文件**不在仓库中**：原版强解工具和官方 Shark/OPPO ABL 等没有清晰的再分发许可。你若已合法取得原版工具，可以按下文自行提取/放置；`flash-abl.sh` 会核对工程 ABL 的精确 SHA-256，不会接受其他镜像。

## 获取渠道

| 文件 | 从哪里获取 |
| --- | --- |
| `oplus8e-unlock-original.exe`（原版强解工具） | 公开仓库不托管。原工具“关于”文本标注作者 QQ `3937433501`、交流 Q 群 `1106590769`（仅转述工具内信息，未独立核实）；或向最初分享给你该工具的人索取。核对 SHA-256 `13ca4455…`。 |
| `oplus8e-unlock-SharkEn-fixed.exe` | 本地重建：用原版 exe + `fetch-public-assets.sh` 下载的 Shark-en/KernelSU APK 跑 `repack_carchive.py`，命令见下。 |
| `abl_ubl.img` | 原版 exe 内置 `resources\abl_ubl.img`，用 `scripts/extract-carchive.py` 提取，命令见下。没有独立发布源可替代。 |
| `Shark_official_2.6.35.apk`（可选回滚） | 上游 release：[GitHub v2.6.35](https://github.com/Yunnijian/Shark-Releases/releases/tag/v2.6.35) 或 [Gitee](https://gitee.com/puci1/Shark/releases) 的 `Shark-v2.6.35.apk`。官方该资产 SHA-256 为 `78ab80d704bd1caafce0af38e87877f3c83b010e9d9c4385b024ba1313cb2d7c`（已下载核对）。 |
| `abl_stock_a.img` / `abl_stock_b.img` | 必须在你自己的设备解锁前，用 `sh scripts/flash-abl.sh` 默认只读模式备份；不存在可从别人处下载的“通用原厂备份”。 |
| OPD2409 C.35 全量包 | 见 `SKILL.md` 的“闭源/需自备资产从哪里获取”或 `references/02-slot-a-and-firmware.md` 的下载链接；必须使用 OPD2409_16.0.10.600(CN01) / C.35。 |

## 清单与期望哈希

| 放置路径（被 `.gitignore` 忽略） | SHA-256 | 用途 |
| --- | --- | --- |
| `assets/img/abl_ubl.img` | `2ecda4c71c893b27863aade8c74d273720a94ef0b89188dc9cb4d313ccf20a72` | 工程 ABL，解锁必需 |
| `assets/exe/oplus8e-unlock-original.exe` | `13ca44553ae9154a4b8c8ebd892368212eaced7e355e0564b794edd26acf1f84` | 原版 `欧加真8E强解.exe`（文件名在包内为 ASCII） |
| `assets/exe/oplus8e-unlock-SharkEn-fixed.exe` | `95362c376c0583a9f433550425abee5b4cab69d1676c69e33b241bf47ff02f03` | 修复版 exe，可由原版 + 公开 APK 重新打包 |
| `assets/apk/Shark_official_2.6.35.apk` | `78ab80d704bd1caafce0af38e87877f3c83b010e9d9c4385b024ba1313cb2d7c` | 可选：回滚官方 Shark |
| `assets/img/abl_stock_a.img` | `9316d95ae37c3a2d5c91c966bddf298e3006aa2d698b42b1b03700c00b56fd9f` | 可选：本机解锁前原厂 ABL 备份 |
| `assets/img/abl_stock_b.img` | `aa7e6ae176a522c1eaf7c40f5c2e7f7bc7b7204084e3c5ab91c3be6bef40e54a` | 可选：本机解锁前原厂 ABL 备份 |

完整清单和实测使用方式见 `references/01-root-and-unlock.md`。没有 `assets/img/abl_ubl.img` 时不要运行 `flash-abl.sh --write`；脚本会拒绝。

## 如果你有原版 `欧加真8E强解.exe`

1. 从原版 PyInstaller 归档提取工程 ABL（它只是原工具里的 `resources/abl_ubl.img`，并非新制作的绕过文件）：

   ```sh
   python3 scripts/extract-carchive.py /path/to/欧加真8E强解.exe --outdir .private/original \
     --entry 'resources\abl_ubl.img' \
     --entry 'resources\base.apk' \
     --entry 'resources\KernelSU.apk'
   mkdir -p assets/img assets/exe
   cp .private/original/resources/abl_ubl.img assets/img/abl_ubl.img
   cp /path/to/欧加真8E强解.exe assets/exe/oplus8e-unlock-original.exe
   shasum -a 256 assets/img/abl_ubl.img
   # 应为 2ecda4c71c893b27863aade8c74d273720a94ef0b89188dc9cb4d313ccf20a72
   ```

2. 下载公开资产并重建修复版 exe（可选，Windows 用户）：

   ```sh
   sh scripts/fetch-public-assets.sh
   python3 scripts/repack_carchive.py \
     assets/exe/oplus8e-unlock-original.exe \
     assets/exe/oplus8e-unlock-SharkEn-fixed.exe \
     --replace 'resources\base.apk=assets/apk/Shark-en_2.6.10.apk' \
     --replace 'resources\KernelSU.apk=assets/apk/KernelSU_v3.3.2_official.apk'
   ```

   输入文件哈希正确时，产物应是 `95362c376c0583a9f433550425abee5b4cab69d1676c69e33b241bf47ff02f03`；若不同，先核对原版 exe 与公开资产版本。

3. 把所有自备文件放在 `assets/` 对应位置后再运行 `sh scripts/install-skill.sh`（或手动复制整个目录到 `~/.dsh/skills/`），安装后的技能副本也会包含这些资产。不要把私有文件提交到公开仓库（`.gitignore` 已忽略 `assets/apk/`、`assets/img/`、`assets/exe/`）。

## 没有原版工具可以做什么

仍可使用本仓库了解并审查完整流程、公开组件的下载脚本、OTA 元数据与故障排查；但无法凭空取得工程 ABL/原版工具。不要从不明来源下载这些二进制；向原作者或你信任的来源确认授权与哈希。

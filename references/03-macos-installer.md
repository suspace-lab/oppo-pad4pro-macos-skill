# 03 启动并操作 macOS 安装环境

参考项目：<https://github.com/yzddmr6/onepluspad-2pro-macos>。安装文档：<https://github.com/yzddmr6/onepluspad-2pro-macos/blob/main/docs/INSTALL.md>。本机使用的是 release **v0.17.0**。

## 1. 准备 installer.img

本包已带 `assets/img/installer_v0.17.0.img`（96 MB）

```text
大小: 100,663,296 字节
SHA-256: 30804b06abff8f947917b42bd3ba2e463432eb538325463b142e6bd08b38f8d9
```

对应 release 资产：<https://github.com/yzddmr6/onepluspad-2pro-macos/releases/tag/v0.17.0>，`PREBUILT-SHA256SUMS` 中 `installer.img` 一行。以后如有更新版本，以 release 的 `PREBUILT-SHA256SUMS` 为准，不要混用不同版本的 `installer.img` 与预构建包。

## 2. 前提与启动

- 已解锁，当前槽 A，已重新写入工程 ABL（见 02）。
- 使用一根**已知能在 fastboot 下枚举的 USB 2.0 Type-C 数据线**。本机一条 5 Gbps 线在 Android/ADB 下正常，但 fastboot 模式下主机完全看不到设备；换 2.0 线后同一个菜单立即被 `fastboot devices` 识别。
- 平板在 bootloader fastboot，**不能是 fastbootd**。
- 充电器接上，Wi‑Fi 能访问 GitHub 与 Apple（安装器会下载约 13 GiB）。

```sh
fastboot devices
fastboot -s <SERIAL> getvar current-slot   # a
fastboot -s <SERIAL> getvar unlocked       # yes
fastboot -s <SERIAL> getvar is-userspace   # no

fastboot -s <SERIAL> boot assets/img/installer_v0.17.0.img
```

本机实测输出：`Sending 'boot.img' (98304 KB) OKAY [ 2.261s]`、`Booting OKAY [ 0.300s]`。之后电脑不再参与 USB 控制，启动界面出现在平板上；安装环境不提供 ADB。

## 3. 平板上的安装向导

界面为触控，可在右上角切换 English/中文。顺序：

1. **欢迎**：核对型号（OPPO Pad 4 Pro / OPD2409）、16 GB 内存、512 GB、Bootloader 已解锁、电量。点「开始」。
2. **选择布局**：四种布局。512 GB 机型的默认值：
   - macOS：仅 macOS，macOS 约 443 GiB
   - **Android + macOS**：保留原厂 Android，Android 16 GiB + macOS 约 443 GiB（本机实际选了这个）
   - Ubuntu + macOS：为 Ubuntu 预留，macOS 约 221 GiB
   - Android + Ubuntu + macOS：Android 16 GiB + Linux + macOS 约 221 GiB

   布局决定最终系统；选好后通常还要核对下面的语言与地区。想要保留 Android 备选就选 Android + macOS；只想要 macOS 就选 macOS。装好后含 Android 的布局不要再装 ColorOS 更新。
3. **macOS 管理员**：填写自己的用户名（小写字母开头，仅小写字母/数字/下划线，最多 31 位）和密码两遍；或点「使用默认账户」得到公开账户 `erhai` / `yzddmr6`。用默认账户的，装好后请在终端运行 `passwd` 修改；不要用别处正在使用的密码。
4. **Wi‑Fi**：选 2.4/5 GHz 网络并输入密码。连接受阻时会提示密码错误、无地址或超时。需要访问 GitHub（`github.com`、`objects.githubusercontent.com`）与 Apple（`updates.cdn-apple.com`、`wkms-public.apple.com`）；安装器 Wi‑Fi 屏还有可选的「HTTP 代理」输入框。
5. **确认安装**：阅读“将清空/保留”，默认会清空整台平板并重新分区。按住 **「按住 2 秒开始」** 两秒。本机实测分区表、擦除 userdata/metadata、格式化 ESP、清零 `macos_nvram` 在开始后约 1 分钟内完成。
6. **安装中**：步骤为检查设备 → 分区 → 下载 → 组装系统盘 → 写入启动。界面显示百分比、剩余时间、已下载/总量/速度。**充电器保持连接，不要关机。**
7. **安装完成**：点「重启进入 macOS」（本机也支持等待 10 秒自动重启）。多系统布局开机默认进 macOS；只装 macOS 时开机按住音量键可打开菜单。

## 4. 下载“没速度”时怎么判断

下载分两段，来源不同：

| 阶段 | 来源 | 内容 | 本机实测 |
| --- | --- | --- | --- |
| 先 | GitHub Releases | `installer.img` 96 MB + 4 个预构建包约 14.5 MB（boot 447 KB、host-tools 755 KB、kernel 8.47 MB、userland 4.89 MB） | 直连约 **35～55 KB/s**，慢但会前进；约 13 分钟完成 |
| 后 | Apple CDN + 密钥服务 | 约 13 GiB 的系统文件、内核成员/解密密钥 | 本机 `wlan0` 实测约 **4.8 MB/s**，正常 |

因此“界面停在 0% / 速度很慢”多数发生在前段 GitHub；不要误判成 Apple 下载。**它通常会继续，只是慢，不要急着退出。** 从开始下载到安装完成本机用了约 1 小时（GitHub 约 15 分钟 + Apple 约 40 分钟 + 组装/写入）。

注意：安装界面最开始的 `0.0%` 也可能是校验 7.6 GB 数据或等待首个进度刷新，几分钟不动并不等于死了。若超过约 15 分钟仍无任何变化，再查日志/网络。

### 可选的排查方法

1. **查安装器 USB 串口日志**。安装环境启动后 Mac 会出现 `/dev/cu.usbmodem<SERIAL>1`（SERIAL 为平板序列号）。可以用参考项目 `tools/installer/transport.py` 的 `Serial` 类对安装器执行只读命令，查看：
   - `/run/erhai-installer-*/downloads/` 下的 `prebuilt/*.part` 或 `apple/*.part`
   - `/run/setup-esp/EFI/erhai-installer/install.log`（ESP 挂在 `/run/setup-esp` 时）
   - `/proc/net/dev` 的 `wlan0` 收包字节数，隔几秒做差算速度
   若只读打开串口不够，需要读写权限；DSH 沙箱下写串口可能被拒绝，需用户授权。不要把串口命令当成普通 ADB。

2. **换网络**：参考 FAQ 建议换成能访问 GitHub 的网络（带代理的路由器/电脑热点），或在安装器 Wi‑Fi 屏填写局域网 HTTP 代理。仅支持 HTTP 代理；示例地址 `192.168.1.10:7890`。

3. **本包附带的可选加速脚本** `scripts/lan_proxy_relay.py`（**实验性，不是安装必需**）：
   - 在 Mac 上监听 `0.0.0.0:18888`；`CONNECT` 到 GitHub 域名时转发给本机 Clash 混合端口 `127.0.0.1:7897`，其他域名则通过 DoH（AliDNS）解析真实 IPv4，并用 `IP_BOUND_IF` 绑定 `en0` 直连，绕开本机 Clash TUN 的 fake-IP 慢路径。
   - 本机实测：LAN 代理下 GitHub 约 1.2～2.7 MB/s，Apple 约 4 MB/s（当时平板直连 Apple 已约 4.8 MB/s；最终成功安装**没有使用**这个代理，因 GitHub 慢段已经自己走完）。这是一个排障加速工具，需要按你的网络修改 `IFACE`/Clash 端口，且脚本假设 Clash 混合端口为 HTTP 代理。
   - 如果要从头重试安装器，需要重启/提前中断安装并让安装器续跑；本机没有实际走“重启→续跑→经代理下载”的完整链路，不能把它当成已实测的全自动修复。先确认数据备份与当前 `state.json` 可续跑，再操作。
   - 平板侧只需在 Wi‑Fi 屏的 HTTP 代理填 `<MAC_LAN_IP>:18888`（按你 Mac 的局域网 IP 替换）；安装器会做 TCP 连通性测试。

4. **不要让 Apple 下载也走慢代理**：本机曾测到全量走 Clash 时 Apple 约 1.2 MB/s，而直连/直出约 4～26 MB/s。代理是否值得用取决于你的网络；看到 Apple 阶段慢时，先测速再决定。

## 5. 安装完成后验证

在平板的“终端”里运行（无需 ADB）：

```sh
sw_vers
# 本 reference 的 v0.17.0 目标: ProductVersion 27.3.1, BuildVersion 26C91
ioreg -p IODeviceTree -n chosen -r -l | grep system-firmware-version
```

本机用户确认安装完成并重启进入 macOS。Mac 侧看到两个 macOS 调试串口 `/dev/cu.usbmodemERHAIDBG1`（内核日志，读到 `Sm8750Wifi80211`、`AppleKeyStoreUserClient`、`NativeGopDisplay`、`ErhaiBacklight` 等）和 `ERHAIDBG3`（提示需 `sm8750-usb-shell=1` 才有 USB shell）；`ERHAIDBG1` 的日志证明运行的是 macOS 内核，但本技能没有在 Mac 上直接执行 `sw_vers`，版本以上述平板终端输出为准。

安装后的提醒：

- 使用默认账户 `erhai / yzddmr6` 的，首次登录后执行 `passwd` 修改。
- 含 Android 的布局装好后**不要在 Android 里安装 ColorOS 更新**；虚拟 A/B 更新会写 A 槽动态分区，破坏启动菜单/Android。
- 不要升级到 ColorOS 17；准备解锁前也一样。
- 本技能不包含 Apple 文件或完整 macOS 镜像；安装器会在平板上现场下载。
- 若安装中途停下：保持充电器，按住电源+音量下进入 fastboot，再次 `fastboot boot installer.img`；欢迎屏第一项会提供续跑。不要手动 `fastboot erase boot_a`，也不要在 fastbootd 里装。

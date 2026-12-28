# 05 校验与证据

## 实测设备

| 项 | 值 |
| --- | --- |
| 型号 | OPPO Pad 4 Pro（OPD2409），项目号 24924 |
| 内存 / 存储 | 16 GB / 512 GB |
| Android | 16，ColorOS 16，`OPD2409_16.0.10.600(CN01)` |
| 增量版本 | `V.32944c8-cc393b-cc393a` |
| OTA 版本 | `OPD2409_11.C.35_1350_202609120015` |
| 内核 | `6.6.118-android15-8-gc4127a25dcf3-ab15863337-4k` |

> 公开仓库不包含闭源二进制；下表的哈希仍用于校验你从原版工具/自己设备取得的自备文件，详见根目录 `PRIVATE_ASSETS.md`。

设备序列号已在文档中省略；证据日志已检查不含本机路径或序列号。未随包附手机截图/照片（含个人画面），仅保留必要的文本日志。

## 文件哈希

| 文件 | SHA-256 |
| --- | --- |
| `assets/apk/Shark-en_2.6.10.apk` | `ca823a983524d80b9f621022fd385aba7250f8ba75cc5650baccbad71354d800` |
| `assets/apk/KernelSU_v3.3.2_official.apk` | `6ec8cf9be90b88328e9298702b43be42c1d12f8843c34dddf8de6bee38115790` |
| `assets/apk/Shark_official_2.6.35.apk` | `78ab80d704bd1caafce0af38e87877f3c83b010e9d9c4385b024ba1313cb2d7c` |
| `assets/exe/oplus8e-unlock-original.exe` | `13ca44553ae9154a4b8c8ebd892368212eaced7e355e0564b794edd26acf1f84` |
| `assets/exe/oplus8e-unlock-SharkEn-fixed.exe` | `95362c376c0583a9f433550425abee5b4cab69d1676c69e33b241bf47ff02f03` |
| `assets/img/abl_ubl.img` | `2ecda4c71c893b27863aade8c74d273720a94ef0b89188dc9cb4d313ccf20a72` |
| `assets/img/abl_stock_a.img` | `9316d95ae37c3a2d5c91c966bddf298e3006aa2d698b42b1b03700c00b56fd9f` |
| `assets/img/abl_stock_b.img` | `aa7e6ae176a522c1eaf7c40f5c2e7f7bc7b7204084e3c5ab91c3be6bef40e54a` |
| `assets/img/installer_v0.17.0.img` | `30804b06abff8f947917b42bd3ba2e463432eb538325463b142e6bd08b38f8d9` |
| `assets/logs/shark-en-success.log` | `d3e0b9954eb650d2f2247ef2097dd5bae7beadbba8c08b0c7095fb07cd981049` |
| `assets/ota/OPD2409_C.35_metadata.txt` | `254281f141a25b7b33564039364937b858c61812ea2b16d333fb3c678611b5c9` |
| `assets/ota/OPD2409_C.35_payload_properties.txt` | `a95eaa38e55e2934a622de28e06b22c42c09ea3bfdf611f0f26da1ee7598a3c7` |

外部文件（不随包分发）的校验：

```text
OPD2409_16.0.10.600(CN01) C.35 全量包
  文件名：以下载来源为准
  大小: 8,159,700,318 字节
  SHA-256: 未随本技能分发；请以下载来源/官方提供的校验为准。元数据文本见 assets/ota/。
```

`assets/img/abl_stock_a.img` 与 `assets/img/abl_stock_b.img` 是解锁前从本机读出的原厂 ABL（两者不同）。`abl_ubl.img` 是原工具内置的工程 ABL；OTA 后曾只读确认 `abl_a` 被覆盖成了原厂镜像（与 `abl_stock_b.img` 相同哈希），`abl_b` 仍是工程镜像；重新写入后两槽均为 `2ecda4…`。

## 关键验证记录

### 官方 Shark 失败

官方 Shark 2.6.35 的数次历史记录分别失败在 `fake_cred`、`selinux`、`fake_uid`、`cred` 阶段；失败时典型日志：

```text
PROBE_OK
[ids] page_alloc=275 page_free=273 pairs=1029 votes=1026
[calib] timers=512
[chase] plant1 disabled
[+] plant1 free_seen=1 burst hit=0 after 3008ms
[-] plant1 burst missed (free_cpu=7 theft=-1); holding zombie
[-] stage selinux failed
FAIL=selinux REASON=selinux T=4759ms
FAIL_EXIT=selinux ... exploit exit=13
```

### Shark-en 2.6.10 成功

完整日志：`assets/logs/shark-en-success.log`。关键行：

```text
LATE_LOAD_RC=0
MODULE_LOADED
SU_ID_RC=0
DONE
exploit exit=0
KernelSU module loaded
```

同一时刻检查：

```text
adb shell "su -c 'id'"
uid=0(root) gid=0(root) groups=0(root) context=u:r:ksu:s0
getenforce -> Enforcing
/proc/modules -> kernelsu 192512 1 - Live ...
```

### 解锁前后

```text
# 解锁前
ro.boot.flash.locked=1
ro.boot.verifiedbootstate=green
ro.boot.vbmeta.device_state=locked
current-slot: b

# fastboot flashing unlock 返回 OKAY 后，用户于屏幕确认
# 重置重启后
ro.boot.flash.locked=0
ro.boot.verifiedbootstate=orange
ro.boot.vbmeta.device_state=unlocked
ro.boot.slot_suffix=_b
```

### fastboot 识别与线材（用户后续复测补充）

本机最终确认：一条标称 **5 Gbps 的 USB-C 线**在 Android/ADB 下可以正常识别，但进入 fastboot 后主机完全枚举不到设备；换用 **USB 2.0 Type-C 数据线**后，同一个 START 菜单下 `fastboot devices` 正常。这个因素与“全量 OTA 覆盖活动槽工程 ABL”相互独立；排查时应先换 2.0 数据线，再核对工程 ABL。本文档其余位置提到的 USB/端口检查包含此结论。

### 切 A 槽与重写 ABL

全量安装完成、点“立即重启”后：

```text
ro.boot.slot_suffix=_a
ro.boot.flash.locked=0
ro.boot.verifiedbootstate=orange
ro.boot.vbmeta.device_state=unlocked
ro.build.display.id=OPD2409_16.0.10.600(CN01)
```

随后重写工程 ABL 并重启，得到：

```text
fastboot devices -> <SERIAL> fastboot
unlocked: yes
current-slot: a
is-userspace: no
fastboot boot installer_v0.17.0.img
  Sending 'boot.img' (98304 KB) OKAY [ 2.261s]
  Booting OKAY [ 0.300s]
```

安装环境下载阶段：

```text
GitHub installer.img (96 MB) + 4 个预构建包（约 14.5 MB）直连合计约 13 分钟（35–55 KB/s）
之后 Apple 文件阶段（wlan0 实测）约 4.8 MB/s
```

### macOS 启动

安装完成并由用户确认重启进 macOS 后，Mac 上出现 `/dev/cu.usbmodemERHAIDBG1` 和 `ERHAIDBG3`。只读串口日志包含：

```text
Sm8750Wifi80211: en0: ...
IOUC AppleKeyStoreUserClient failed MACF in process pid ...
NativeGopDisplay: Sm8750SwapBrightnessV1 swap brightness ...
ErhaiBacklight ...
```

`ERHAIDBG3` 输出：`Sm8750Dwc3: port 1 is the user pipe; boot with sm8750-usb-shell=1 to get /dev/sm8750usb`。这证明 macOS 内核和项目驱动已运行；**版本未由本技能在 Mac 上执行 `sw_vers` 直接验证**，用户确认“装好了”；按 v0.17.0 参考文档预期 `27.3.1` / `26C91`。

## 未覆盖/未验证

- OPD2413、OPD2415、其他内核/固件、其他 ColorOS 版本未实测。
- C.35 全量包本体未随技能分发；仅验证了本机下载的该版本包（元数据、实际安装）。
- `scripts/lan_proxy_relay.py` 只做了 Mac 侧代理吞吐和安装器到代理 TCP 连通性测试；最终安装没有实际走代理续跑流程，不能保证在其他网络/Clash 配置下可用。
- 解锁/安装会清空数据；本技能不包含个人数据恢复。
- 未提供回锁、EDL 救砖、其他机型移植或 macOS 深度功能验证。
- 全量包/官方 Shark/原版强解工具的再分发权利不在本项目控制范围内，见 06。

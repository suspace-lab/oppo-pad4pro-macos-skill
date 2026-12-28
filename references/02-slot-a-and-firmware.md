# 02 从 B 槽回到 A 槽：本地安装同版本全量包

## 为什么必须做这一步

参考项目 `onepluspad-2pro-macos` 的平板安装器要求：

```text
fastboot getvar current-slot  ->  a
fastboot getvar unlocked      ->  yes
fastboot getvar is-userspace  ->  no
```

本机实测在解锁后活动槽是 **B**（很多接收过系统更新的平板都是这样）。此时直接运行安装器会报 `Only active slot A is supported`。

**不要用 `fastboot --set-active=a` 切换**：A 槽的启动分区仍是旧版 Android，与已经更新的系统不匹配；即便 macOS 能装上，启动菜单里的 Android 也可能起不来。

正确做法：在 B 槽的原厂 Android 里，通过“软件更新 → 本地安装”安装**同一版本的完整系统包**。系统会把新系统写入 A 槽，并从 A 槽启动。

## 本机使用的全量包

- 设备：OPD2409（OPPO Pad 4 Pro）
- 版本：**OPD2409_16.0.10.600(CN01)**，ColorOS 16 / Android 16
- 固件/OTA ID：**OPD2409_11.C.35_1350_202609120015**
- 完整包大小：**8,159,700,318 字节（7.60 GB）**
- 下载来源：[欧加真 ROM 下载站：OPD2409 C.35 全量包](https://yun.daxiaamu.com/OPPO_Roms/OPPO%20Pad%204%20Pro/ColorOS%20OPD2409_16.0.10.600(CN01)%20C.35/)（夸克/迅雷/百度网盘）或 [ONFIX 同版本页面](http://onfix.cn/rom/1064772)
- 本包没有分发 7.60 GB 的 OTA 本体；只附带 `assets/ota/` 的元数据与 payload 属性，供核对。完整包的 SHA-256 见 05 文档。

下载的 ZIP 应当是一个 OTA zip，而不是解压后的文件夹。内部条目应为：

```text
payload.bin
payload_properties.txt
care_map.pb
META-INF/com/android/metadata.pb
META-INF/com/android/metadata
```

核对 `META-INF/com/android/metadata` 关键行（本机实测）：

```text
ota-id=OPD2409_11.C.35_1350_202609120015
ota-type=AB
pre-device=OP615CL1
product_name=OPD2409
post-build=OPPO/OPD2409/OP615CL1:16/AP3A.240617.008/V.32944c8-cc393b-cc393a:user/release-keys
post-build-incremental=V.32944c8-cc393b-cc393a
version_name=OPD2409_16.0.10.600(CN01)
forbid_ota_local_update=false
wipe=0
```

`forbid_ota_local_update=false` 表示允许本地安装。**不要安装到不同型号、不同版本或 ColorOS 17 的包。**

## 操作步骤

以下命令都在电脑上执行，平板通过 USB 连着电脑、Android 已启动、USB 调试已授权。

1. 确认设备已经解锁且当前在 Android：

   ```sh
   adb devices -l
   adb shell 'getprop ro.boot.flash.locked; getprop ro.boot.verifiedbootstate; getprop ro.boot.slot_suffix'
   # 0 / orange / _b（或 _a）
   ```

2. 把一个命名的全量包推到平板的 `/sdcard/Download/`。本机实测 18.5 MB/s，约 7 分钟：

   ```sh
   adb push <本地全量包.zip> /sdcard/Download/OPD2409_16.0.10.600_CN01_C.35_full.zip
   ```

3. 在平板上进入：

   **设置 → 关于本机 → 软件更新 → 右上角「更多选项」→「本地安装」**

   本机实测点击「关于本机」页上方的版本卡片可以打开软件更新页。软件更新页可能正在“检测更新”，不用管，直接点右上角菜单 → 本地安装。

4. 在文件选择器中选 `Download/OPD2409_16.0.10.600_CN01_C.35_full.zip`。随后应出现：

   - 软件版本：`OPD2409_16.0.10.600`、`7.60 GB`
   - 安装提醒：本地文件包安装为非常规安装方式……
   - 按钮：**立即安装**

5. 点「立即安装」。本机进度：前约 1 分钟可能停在 `0.0%`（在校验），随后到 4.7%、18%、64.2%、100%；整个安装约 13 分钟。**保持充电器和 Wi‑Fi，不要断电/关机/退出。** 安装期间 `update_engine` 高 CPU 属正常。

6. 进度到 100% 后按钮变成 **「立即重启」**，点它。设备重启后核对：

   ```sh
   adb wait-for-device
   adb shell 'getprop ro.boot.slot_suffix; getprop ro.boot.flash.locked; getprop ro.boot.verifiedbootstate; getprop ro.boot.vbmeta.device_state; getprop ro.build.display.id'
   # _a / 0 / orange / unlocked / OPD2409_16.0.10.600(CN01)
   ```

   若出现 `Only active slot A is supported`，说明还没切到 A，回到第 3 步。

7. **关键：重新写入工程 ABL。** 全量 OTA 会把活动槽 `abl_a` 的工程 ABL 覆盖回原厂 ABL。本机在 OTA 后只读读回：

   ```text
   abl_a 哈希 aa7e6ae176a522c1eaf7c40f5c2e7f7bc7b7204084e3c5ab91c3be6bef40e54a  (= 原厂备份 abl_b)
   abl_b 哈希 2ecda4c71c893b27863aade8c74d273720a94ef0b89188dc9cb4d313ccf20a72  (= 工程 abl_ubl.img)
   ```

   当时当前槽是 A，所以实际启动用的是被恢复成原厂的 `abl_a`；`adb reboot bootloader` 后主机在一次尝试中看不到 fastboot，设备回到 Android。重新把工程 ABL 写入双槽后，`adb reboot bootloader` 10 秒内出现 `fastboot devices`，且状态是 `unlocked: yes`、`current-slot: a`、`is-userspace: no`。

   解锁清空数据后 Shark-en/KernelSU 也会被移除；重新取临时 root、写入工程 ABL：

   ```sh
   adb install -r assets/apk/Shark-en_2.6.10.apk
   adb install -r assets/apk/KernelSU_v3.3.2_official.apk
   sh scripts/get-temp-su.sh
   sh scripts/flash-abl.sh --write --reboot
   ```

   > 不是所有 OTA/固件组合都会覆盖 ABL，但本机已实测会发生。OTA 后、启动安装环境前，务必确认 `abl_a` 里是工程镜像，或者直接重跑 `flash-abl.sh --write`。

8. 再次确认：

   ```sh
   fastboot getvar unlocked      # yes
   fastboot getvar current-slot  # a
   fastboot getvar is-userspace  # no
   ```

之后进入 [03 macOS 安装环境](03-macos-installer.md)。

## 可选：本地安装灰色/点击无反应

- 在“设置 → 关于本机”里连续点版本号 7 次开启开发者选项（不同 ColorOS 版本位置可能略有不同），确保 USB 调试/USB 安装已启用且已连接 Wi‑Fi；重试。
- 确认选的是 **ZIP 文件**，不是解压后的 `payload.bin`；确认文件名与版本匹配。
- 不要从 ColorOS 17 的在线更新入口升级；只从本地安装选择 C.35 完整包。

## 数据与 ABL 备份

- 解锁时已经清过一次数据；本地 OTA 完成后 Android 数据可能仍是空的，按需重新设置。
- 写入工程 ABL 前，`flash-abl.sh` 会再次把两个槽备份到本地 `abl-backup-<时间>/`；保留它。
- 本机解锁前原厂备份在 `assets/img/abl_stock_a.img`、`assets/img/abl_stock_b.img`，哈希见 05；它们只对应这版 C.35 的原始状态，不要用于其他固件。
- 全量包说明 `wipe=0` 只是包属性；解锁/切槽/本地安装组合可能仍导致用户数据不可用，操作前按清盘处理。

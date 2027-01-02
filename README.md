## 刷机教程

效果图:
<img width="72" height="160" alt="cam1" src="https://github.com/user-attachments/assets/a0f43724-7081-4fe9-bca1-649f364d7110" />



1. 从 Releases 下载 `cos17_v1.2_flash.zip.part01` ~ `part05`
2. 合并：`copy /b cos17_v1.2_flash.zip.part* cos17_v1.2_flash.zip`，解压得到 `v1.2_flash/`
3. 手机解锁 Bootloader，关机 → 按住 **音量下 + 电源** 进 fastboot
4. 双击 `一键刷机.bat` / `flash-ui.bat`（图形界面）或 `flash.bat`
5. 首次开机 2~4 分钟

详细见 Release 附件 `TUTORIAL.md`。

---

# Xiaomi Mi 11 (`venus`) ColorOS 17 (Android 17) Port

> 小米 11（venus / M2011K2C）→ **ColorOS 17（Android 17）** 移植刷机包 + 构建记录
>
> 供体：**OnePlus 13 国行 ColorOS 17 `PJZ110_17.0.0.103(CN01)`**
> 底包：**LineageOS 23.2 `venus`（2026-12-09）** 的 vendor / odm / vendor_dlkm / kernel

本仓库基于 [`xhf0713/xiaomi-mi11-venus-coloros17`](https://github.com/xhf0713/xiaomi-mi11-venus-coloros17) 的工具链构建，
并补充了本机实测的完整构建脚本、产物和刷机记录。

## 实测状态（小米 11 真机，2026-12-26）

| 项目 | 状态 |
|---|---|
| 开机 | ✅ `boot_completed=1`，Android 17，`PJZ110_17.0.0.103(CN01)` |
| 显示 / 触摸 | ✅ |
| 电池 / 充电 | ✅ 电量正常显示，充电正常 |
| 相机 HAL | ✅ 13 个 camera device |
| 音频 HAL | ✅ audioserver 正常 |
| Wi-Fi / 4G / 蓝牙 | ✅（LineageOS venus vendor） |
| 相机 | ✅ LineageOS Aperture 预装（原 OPPO 相机已禁用） |
| 指纹 | ⚠️ 已知不可用（AIDL V4 已配置，但 ColorOS 走私有命令） |
| 人脸解锁 | ⚠️ 不可用（缺 Megvii/SenseTime HAL） |
| 小布助手 | ⚠️ 首次打开提示"定制应用"（见下） |

## 刷入方法（fastboot）

发布页（Releases）提供：

- `cos17_super.img`（分卷压缩，**7.67 GB**）：system / system_ext / product / vendor / odm / vendor_dlkm
- `boot-510.img`（Linux 5.4 内核，`uname` 已伪造为 5.10.30，Android 17 NetBpfLoad 要求 ≥5.10）
- `vendor_boot-erofs.img`（fstab 已改为 EROFS）
- `dtbo.img` / `vbmeta.img`

```powershell
fastboot set_active a
fastboot flash boot_a        boot-510.img
fastboot flash vendor_boot_a vendor_boot-erofs.img
fastboot flash dtbo_a        dtbo.img
fastboot --disable-verity --disable-verification flash vbmeta_a vbmeta.img
fastboot erase misc
fastboot flash super         cos17_super.img
fastboot erase userdata
fastboot erase metadata
fastboot set_active a
fastboot reboot
```

> 首次开机约 2~4 分钟。若 super 为分卷文件，用 `cat part* > cos17_super.img` 合并后刷入。

## 构建流程（Linux / WSL2 Debian）

1. 取 OnePlus 13 C17 全量包（`PJZ110_17.0.0.103(CN01)`，payload.bin）解出
   `system, system_ext, product, my_product, my_stock, my_region, my_heytap, my_bigball, my_carrier, my_engineering, my_manifest`
2. 取 LineageOS 23.2 venus 全量包解出 `vendor, odm, vendor_dlkm, boot, vendor_boot, dtbo, vbmeta`
3. 跑上游 `build_v1.sh`（`/work` 目录结构见 `scripts/setup.sh`），得到 `system/system_ext/product.img`
4. 本仓库补充的三步：
   - `scripts/wsl_patch_boot.py`：把 boot 里 `init_uts_ns.name.release` 从 `5.4.302` 改成 `5.10.30`（等长替换）
   - `scripts/wsl_patch_product.sh`：合并 venus sepolicy（`patches/`）、加入 `zz_venus_adb.rc`
   - `patches/patch_vendor_boot_erofs.py`（上游）：vendor_boot fstab 改成 EROFS
5. `lpmake` 组装 super（6 个分区，`--virtual-ab --sparse`，device-size 9126805504）
6. `scripts/flash_cos17.ps1` 刷入（含序列号绑定 `29d65004`）

详见 `docs/build.log` 与 `docs/STATE.md`。

## 已知问题

- **小布助手提示"定制应用"**
  首次打开（或在设置向导里）会弹提示"小布助手为定制应用"。原因待查（疑似 OPPO"定制应用"校验与移植后的机型标识 `ro.product.model` 不匹配）；尚未修复。`com.heytap.speechassist` 包本身完整（13.2.0，SYSTEM）。
- **指纹 / 人脸解锁**：与上游一致，不可用。
- **超级分区 8.5 GB 余量较紧**（7.9 GB 使用），后续 OTA 更新会不够。

## 致谢

- [xhf0713/xiaomi-mi11-venus-coloros17](https://github.com/xhf0713/xiaomi-mi11-venus-coloros17) — 移植工具、补丁、sepolicy、文档
- [Stefan-Atanasov/pipa-cos17-port](https://github.com/Stefan-Atanasov/pipa-cos17-port) — `patch_framework.sh` / `patch_sf_waits.py`
- [LineageOS venus](https://download.lineageos.org/venus) — vendor/kernel 底包
- 本项目构建于 2026-12-25~26

## 免责声明

仅用于学习交流。刷机有风险，解锁/刷入第三方 ROM 可能丢失数据或导致设备不可用，请自行承担。

## v1.1 修复版（2026-12-26）

v1.0 首次启动后发现问题：桌面壁纸黑屏、设置二级页面卡顿、相机打不开。
v1.1 补上了上游 README 要求但 v1.0 遗漏的手动步骤：

1. **vendor HAL 补丁**（`patch_venus_vendor_hals.py`）
   - `vendor.qti.hardware.display.composer-service`：跳过 ColorOS 的 `0x040e0000`（SET_LAYER_GENERIC_METADATA）命令、clamp plane alpha → 修复黑屏/卡顿/掉帧
   - `audio.primary.venus.so`：ultrasound 参数函数短路 → 修复音频崩溃
2. **SoundTrigger 补丁**（`patch_soundtrigger.py`）
   - `services.jar`：SoundTrigger 只在 attach 时尝试一次 → 避免 system_server 卡死
3. **相机**：加入 LineageOS `Aperture` + `ApertureLensLauncher` + `ApertureOverlayVenus.apk`（放 `/product`）
4. **`/my_product` 等路径**：`/my_*` 已折进 `/system/my_*`，在 init rc 里补 `on early-init symlink`，修复音频策略 bind-mount 等路径问题
5. **禁用 OPPO 相机**（`com.oplus.camera`，上游说会崩）

## 一键刷机（v1.1）

发布页 `v1.1` 含有：

- `cos17_super.img.part01..05`（共 7.67 GB）
- `boot-510.img` / `vendor_boot-erofs.img` / `dtbo.img` / `vbmeta.img`
- `flash.bat`（一键刷机脚本，中文文件名 `一键刷机.bat`）
- `fastboot-tools.zip`（fastboot.exe + DLL）

用法：把以上文件全部放到同一个目录，解压 `fastboot-tools.zip` 到该目录，**双击 `flash.bat`**。
脚本会自动合并 5 卷 super、刷 boot 链 + vbmeta + super、清空 data、重启。
（也可手动：`copy /b cos17_super.img.part* cos17_super.img` 后按 README 的 fastboot 命令刷。）

## 仍待修复（v1.1 未验证/未修）

- WiFi 打不开（HAL 超时、无 wlan0）
- 插卡无网络（SIM 未识别）
- 小布助手提示"定制应用"
- 指纹 / 人脸解锁


另外...如果觉得好用或者好玩的话... ....

<img width="1080" height="1620" alt="5892021a61f3c4e67b37eb46c778085f" src="https://github.com/user-attachments/assets/38e07348-ab79-4fb6-9f6d-db50c25432da" />
<img width="1037" height="1037" alt="4b738f48fc3fc120a11d99f21c4c6985" src="https://github.com/user-attachments/assets/ec0870a7-80df-4456-a0fd-a83d5a65be6b" />

## v1.3 更新（2026-12-27）

- **enforcing 启动修复**：`/odm` 镜像里的目录缺少 SELinux 标签（`/odm/lib64`、`/odm/bin`、`/odm/etc/vintf`、`/odm/etc/init` → `unlabeled`），
  导致 keymaster / vold / tee / servicemanager 等被拒 → 开机卡第一屏。已在 `odm.img` 里写入 xattr 标签（vendor_file / vendor_configs_file）。
- **相机库路径修复**：`/my_product/lib64` 的 41 个 `.so`（`libCombineLutJni.so` 等）复制到 `/product/lib64`——
  app 的 linker 命名空间 `product-clns-*` 只允许 product 路径（软链/复制到 `/system/lib64` 会被命名空间拒绝）。
- **性能 HAL**：从 C17 odm 移植 `vendor.oplus.hardware.performance` 到 `/odm`；
  C17 HAL 需要 C 符号 `CgroupGetControllerPath`，而 AOSP `libprocessgroup.so` 只导出 C++ 修饰名，
  因此加了一个 `libprocessgroup.so` shim（导出 C 符号 + `DT_NEEDED` 指向改名的 `libprocessgroup_c17.so`）→ HAL 进程能起、服务注册成功。
- 移除开机禁用 `com.oplus.camera` 的 init 行；新增相机 HAL 的 SELinux allow（`/persist/sensors`、`default_prop`）。
- 刷机工具升级：Win11 风格 WPF UI、后台 Job 不卡顿、实时进度、防干扰、可选 Root（Magisk / KernelSU Next / APatch）。

发布：`v1.3` release —— `cos17_v1.3_flash.zip.part01..05`（合并后解压，双击 `一键刷机.bat`）。

另见：[docs/MAKE-PACKAGE-NOTES.md](docs/MAKE-PACKAGE-NOTES.md) —— 做包/移植/发布经验总结

## 相机修复（2026-01-02）

- **相机现在可用**：后摄 / 前摄预览正常，Aperture 可拍照、可切换镜头；camera provider 不再崩溃重启。
- 之前 Aperture 黑屏、camera HAL 在 `CSLAcquireDeviceHW`（`/dev/v4l-subdev10`，`CSLHwImageSensor`）处 SIGABRT 崩溃，
  根因是 **/data 里残留的旧相机配置/缓存**（升级后没清数据）。刷机后清一次数据（`erase userdata` + `erase metadata`）即可。
- 实测：v1.6 (17.0.0.103) + 清数据 → 后摄/前摄/拍照 全部正常。

## v1.7 更新（2026-01-02）

- **刷机工具修复**：`flash_ui.ps1` 的进度/日志文件**读写锁冲突** —— 界面定时器每 300ms 读 `flash_progress.txt`（和 `flash_job.log`），
  后台刷机任务同时写入，会报「文件正由另一进程使用」导致刷机中断（实测在刷 super 235/1008 时触发）。
  已改为共享读取（`FileShare.ReadWrite`）+ 后台 `JLog`/`JProg` 写入 8 次重试。
- **相机修复说明**：相机黑屏 / `CSLAcquireDeviceHW` 崩溃是 `/data` 残留旧配置所致 —— 刷机时勾选「清空数据」即可（见上一节）。
- **包内容与 v1.6 相同**（ROM 未变，仅工具与文档更新）：下载 v1.6 release 的 5 个分卷，
  再用本 v1.7 release 的 `flash_ui.ps1`、`README.txt` 覆盖即可。

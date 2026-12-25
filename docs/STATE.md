# MI11 venus 移植项目 — 精简状态（2026-12-26 02:30）

> 长文档在 `HANDOFF.md` / `repo/docs/HANDOFF.md`。这里只放"当前该干什么"。

## 设备（当前）
- serial `29d65004`，**跑着 ColorOS 17（Android 17）**，已启动完成（boot_completed=1）
- 已刷：boot-510（uname 5.10）+ vendor_boot-erofs + dtbo + vbmeta(禁用校验) + **cos17_super.img**
- userdata/metadata 已擦；slot a
- 硬件体检：显示 ✓、触摸 ✓、电池 100% 充电 ✓、camera HAL 13 设备 ✓、audio HAL ✓、0 崩溃
- 待测：WiFi/4G/蓝牙、相机 App、喇叭声音、手势；已知限制（仓库 README）：指纹、人脸解锁不可用

## C17 移植（已完成）
- 方案：OnePlus 13 C17（PJZ110_17.0.0.103）system + LineageOS 23.2 venus vendor/kernel/odm/vendor_dlkm
- 参考仓库：github.com/xhf0713/xiaomi-mi11-venus-coloros17；外部依赖 pipa-cos17-port 的 patch_framework.sh + patch_sf_waits.py
- 构建在 **WSL Debian**（`D:\Xiaomi11\wsl\Debian`，6GB 内存上限的 .wslconfig）+ qemu-aarch64（secilc）
- 构建脚本：`/work/tools/build_v1.sh` → `/work/out/v1/{system,system_ext,product}.img`
- 额外手动步骤（已做）：
  - `wsl_patch_product.sh`：追加 venus_product_sepolicy.cil / file_contexts、加 zz_venus_adb.rc 到 product
  - `wsl_patch_boot.py`：boot.img 里 init_uts_ns 5.4.302→5.10.30（同长度替换）
  - `patch_vendor_boot_erofs.py`：vendor_boot fstab 改 erofs
  - `check_sepolicy_and_build_product.sh`：secilc 校验 + 重打 product.img（需先挂 /mnt/base_vendor,/mnt/base_odm）
- super：`D:\Xiaomi11\cos17\cos17_super.img`（7.67GB sparse，6 分区：system/system_ext/product/vendor/odm/vendor_dlkm）
- 刷机脚本：`scripts\flash_cos17.ps1`（serial 绑定）
- 成品备份：`D:\Xiaomi11\cos17\out\{boot-510,vendor_boot-erofs,dtbo,vbmeta}.img`

## 关键坑（C17）
- lpmake 输出到大文件时注意 D 盘空间：pagefile.sys 7.25GB 在 D:（+WSL vhdx 30.5GB）→ 已删 MiaoMiaoROM/flash06/_hold 和重复镜像，D 剩 ~15GB
- WSL Ubuntu vhdx 丢失，用的是 Debian；`wsl --manage --set-sparse` 未能压缩（E_INVALIDARG），需重启生效选项未验证
- `cp` 大文件到 /mnt/d 前先查空间（曾经写崩）
- Start-Process 传 wsl 多参数命令会被拆开 → 用单个字符串 `'-d Debian -- bash -lc "..."'`

## 之前 OOS14 移植（保留）
- 成品：`build\super_v0.70.img` + boot_dbg/vendor_boot_force/vbmeta v04（可刷回）
- v0.67 首次双清可启动；手势 RRO 放 `/product/overlay`；framework-res 必须原厂签名；不能删 appsearch.apex
- 充电正常（current_now 负=充电）
- EDL：GPT 扇区单位=4096；备份 `edlwork\gpt_lun*.bin`

## 环境
- `C:\Temp\b28` → `D:\Xiaomi11\parts29`；`C:\Temp\dex` → `D:\Xiaomi11\sys_tree`
- 工具：`tools\platform-tools\{adb,fastboot}`、`tools\mk\{mkfs.erofs,lpmake,simg2img}`、`tools\bt\x\android-14\{apksigner,zipalign,dexdump}`
- 空间：C ≈10.6GB，D ≈15.5GB

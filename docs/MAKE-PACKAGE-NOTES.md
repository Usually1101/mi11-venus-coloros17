# 做包经验总结 — 小米 11 (venus) ColorOS 17 移植

> 本文档总结本项目的做包/移植/提交经验，供以后复用。
> 覆盖：环境、底包、镜像打包、刷机、启动排错、SELinux、相机、性能 HAL、
> ROM 作者显示、刷机脚本、发布上传、UniXNU(iOS) 试水。
> 项目：https://github.com/Usually1101/mi11-venus-coloros17

---

## 0. 一句话流程

```
LineageOS 23.2 venus 的 vendor/odm/vendor_dlkm/kernel
        +
OnePlus 13 ColorOS 17 的 system/system_ext/product/my_*
        ↓ build_v1.sh + patches（merge / SELinux / 配置）
system.img  system_ext.img  product.img  odm.img  vendor.img  vendor_dlkm.img
        ↓ lpmake（super，A/B，sparse）
super.img + boot/vendor_boot/dtbo/vbmeta
        ↓ fastbootd 刷入
小米 11 开机 → CI 17
```

---

## 1. 环境

| 项目 | 说明 |
|---|---|
| 主机 | Windows + **WSL2 Debian**（构建都在 WSL 里做） |
| WSL 磁盘 | vhdx 在 `D:\Xiaomi11\wsl\Debian` → **真正的空间瓶颈是 D: 的剩余空间**（`df` 显示的 920G 是虚拟的） |
| 关键工具 | `lpmake`/`lpunpack`、`mkfs.erofs`、`magiskboot`、`aapt2`、`apksigner`、JDK 17 |
| Python | 3.13（Windows 侧用 `C:\Python314\python.exe`） |

### 踩坑
- **`/mnt/d`（drvfs）非常慢**：编译类操作（XNU clang、大 grep）会在 D 状态卡住，**尽量把编译树放 WSL 原生 ext4**（`/root/...`）。
- **WSL 卡死**：`wsl --terminate` / `wsl --shutdown` 都没反应、`vmmem` 杀不掉 → **只能重启电脑**（发生过多次）。
- **磁盘反复写满**：每次打包前先看 D: 剩余；大文件（zip、分卷、super、分区镜像、源码 tarball）用完即删。
- 脚本里中文/emoji/括号多 → 容易在 PowerShell 引号里出错；**复杂命令一律写成 `.ps1` / `.sh` / `.py` 文件再执行**。

---

## 2. 底包与供体

| 来源 | 内容 |
|---|---|
| **LineageOS 23.2 venus**（2026-12-09） | `vendor` / `odm` / `vendor_dlkm` / `boot`（5.4，patch 成 5.10.30）/ `vendor_boot`（改 EROFS）/ `dtbo` / `vbmeta` |
| **OnePlus 13 ColorOS 17** `PJZ110_17.0.0.103(CN01)` | `system` `system_ext` `product` `my_product` `my_stock` `my_region` `my_heytap` `my_bigball` `my_carrier` `my_engineering` `my_manifest` |
| 设备名 | 改「一加13」，`ro.product.model=PJZ110` |

### 想换新底包（如 17.0.2.300）
- 需要新版本**全量包**（payload.bin ~8GB），增量差分不保证能合并。
- 拿到后要**重跑整套流程**（重新 merge / 补丁 / 打包 / 测试），预计数小时。
- 公开下载多在网盘（夸克/迅雷），不一定能脚本化下载。

---

## 3. 分区 / 镜像 / 打包

### super 参数（SM8350、A/B、sparse）
```sh
lpmake \
  --device-size=9126805504 --metadata-size=65536 --metadata-slots=3 \
  --super-name=super --virtual-ab \
  --group=qti_dynamic_partitions_a:9126604800 \
  --group=qti_dynamic_partitions_b:9126604800 \
  --partition=system_a:readonly:...:qti_dynamic_partitions_a \
  --partition=system_ext_a:... --partition=product_a:... \
  --partition=vendor_a:... --partition=odm_a:... --partition=vendor_dlkm_a:... \
  --sparse \
  -o super_new.img
```
- 只放 `_a` 系列；`--virtual-ab` 会自动补 `_b` 的元数据。
- 14:13 版本 system.img = 5,828,288,512；product 175,263,744；system_ext 877,907,968。

### 打包命令
```sh
# system（注意是 /root/cos17-build/tree/system 这个“镜像根”，不是 tree）
mkfs.erofs -zlz4hc -C65536 -T0 /work/out/v1/system.img /root/cos17-build/tree/system
# product（内含 secilc 校验，需挂 /mnt/base_vendor、/mnt/base_odm）
bash /work/tools/check_sepolicy_and_build_product.sh
# odm 是 loop rw 挂载 ext4 镜像后直接改文件 + xattr
```
- **坑**：`mkfs.erofs` 传错目录（`tree` 而不是 `tree/system`）会得到 6.9GB 的怪镜像。
- `build_v1.sh` 产出 system/system_ext/product；my_* 目录折叠进 `/system/my_*`，靠 init 里 `symlink`（`/my_product` → `/system/my_product`）。

---

## 4. 刷机（fastbootd）

```sh
fastboot set_active a
fastboot flash boot_a        boot-510.img
fastboot flash vendor_boot_a vendor_boot-erofs.img
fastboot flash dtbo_a        dtbo.img
fastboot --disable-verity --disable-verification flash vbmeta_a vbmeta.img
fastboot erase misc
fastboot flash super         cos17_super.img
fastboot erase userdata     # 清数据时
fastboot erase metadata     # 清数据时
fastboot reboot
```

### 关键点
- `adb reboot fastboot` 只到 **bootloader**；还要 `fastboot reboot fastboot` 才进 **fastbootd**，
  用 `fastboot getvar is-userspace` 确认 `yes`。
- **大文件分块一律 `-S 8388608`（8MB）**；16MB 常随机报 `Error reading sparse file`。
- USB 不稳：报 `Couldn't download data`、`no link`、卡死不响应 → **重试 / 重插 / 换口 / 断电重启**。
- 卡在 `getvar`（`fastboot devices` 有设备但 getvar 超时）→ 等一会、重进 fastbootd、或让用户长按电源 10s 重启。
- `fastboot devices` 里出现 `fastbootd` 也不代表一定能刷，先看 `is-userspace`。

---

## 5. 启动排错（最重要的一条）

**enforcing 卡第一屏的根因：`/odm` 目录缺少 SELinux 标签（unlabeled）**
- 现象：`hal_camera_default` / `keymaster` / `tee` / `servicemanager` / `modprobe` 访问 `/odm/lib64`、`/odm/bin`、`/odm/etc/vintf`、`/odm/etc/init` 被拒。
- 试过 `restorecon_recursive /odm` —— **无效**，因为 /odm 只读挂载。
- 正解：**在 odm.img 里给每个文件写 xattr**（loop rw 挂载后）：
  - `/odm/etc*` → `u:object_r:vendor_configs_file:s0`
  - 其余 → `u:object_r:vendor_file:s0`
- 脚本：`fix_odm_xattrs.sh`。
- **CIL 语法**（ColorOS 17 / Android 17）：用 `(typetransition ...)`、`(typepermissive ...)`，
  不能用 `type_transition` / `(permissive ...)`；file 类没有 `get` 权限（会被拒）。
- 排查顺序：`logcat | grep 'avc:.*denied'` → 看是哪个域访问哪个路径 → 补 allow 或修标签。

---

## 6. 相机

- **`/my_product/lib64` 的 41 个 `.so` 要复制到 `/product/lib64`**：
  - app 的 linker 命名空间 `product-clns-9` 只允许 product 路径；
  - 软链或复制到 `/system/lib64` 会报 `is not accessible for the namespace`；
  - 要删掉 `/system/lib64` 里的旧副本（否则冲突）。
- OPPO 相机 (`com.oplus.camera`) 依赖 OPPO 的相机 HAL，**venus 上不兼容**（启动就自杀），
  替代品是 LineageOS Aperture；记得删掉 init 里 `pm disable-user com.oplus.camera` 那行。
- **仍未解决**：camera provider 在 `CSLAcquireDeviceHW`（`/dev/v4l-subdev10`，`CSLHwImageSensor`）
  处 SIGABRT → 取景黑屏；节点存在、权限组对、无 avc 拒绝 → 属 vendor CamX/CHI 深层问题。
  (OPPO 相机已确认无解，需要 OPPO 相机 HAL。)
- **2026-01-02 已修好**：这个问题实际是 **/data 里残留的旧相机配置/缓存** 造成的（升级后没清数据）。
  刷机后 `erase userdata` + `erase metadata` 清一次数据，Aperture 前后摄预览/拍照即正常。
  （排错经历：节点存在、权限组对、无 avc 拒绝 → 不是 SELinux/HAL 问题；清数据后恢复。）

---

## 7. 性能 HAL（`CgroupGetControllerPath` 符号）

- 现象：C17 的 `vendor-oplus-hardware-performance-V1-service` 报
  `cannot locate symbol "CgroupGetControllerPath"`。
- 原因：C17 `libprocessgroup.so` 只导出 **C++ 修饰名**
  `_Z23CgroupGetControllerPathRKNSt3__112basic_string...`，而 HAL 要 C 符号。
- 解法（**重新导出 shim**）：
  1. 真库改名 `libprocessgroup_c17.so`，`patchelf --set-soname libprocessgroup_c17.so`；
  2. 新写 `libprocessgroup.so`：导出 `CgroupGetControllerPath`（C 符号），`DT_NEEDED` 指向
     `libprocessgroup_c17.so`；
  3. 两者都放 `/odm/lib64` 并打 `vendor_file` 标签。
- **教训**：只放「只导出一个 C 符号」的最小 shim 会导致 vendor 进程缺 C++ 符号 → 卡第一屏。
- 结果：HAL 进程能起、`service list` 里能看到；但 Java 侧 `PerformanceManager` 仍报
  `Failed to get performance hal service`（未解决）。

---

## 8. 让「关于本机」显示 ROM 作者

### 走过的弯路（都失败）
1. **改 `ro.build.display.id` / `ro.build.version.oplusrom`**（system/product/my_product 的 build.prop）：
   设备上不生效——这些值被 OPPO 服务在开机时重写。
2. **改 Settings.apk** 加一行 “ROM 作者”：
   - apktool 反编译成功，找到 `res/xml/device_info.xml`，加 Preference 也做了；
   - 回编译失败：`styles.xml: expected reference but got (raw string)`；
   - **更致命**：Settings 是 `sharedUserId="android.uid.system"` + **OPPO 平台签名**，
     我们没有私钥 → 重签名后 PackageManager 直接拒装；去掉 sharedUserId 又会丢系统权限。
     → 此路不通。
3. **persist prop**：`persist.sys.oplus.ota_ver_display`（OPPO 私有，`com.oplus.romupdate` 管理）：
   shell 改被 SELinux 拒；init rc 的 `setprop`（post-fs-data / boot_completed 两个时机都试了）
   仍被覆盖成旧值。

### 成功方案：**内核版本**
- `uname -r` 来自 `init_uts_ns.name.release`，位于 boot 镜像里的内核中。
- 原值 `5.10.30-qgki-g7ede20c8692e`（26 字节）→ 等长替换为
  `5.10.30-Usually🍥-g7ede2`，只改数据字符串不改代码。
- 刷 boot 后 `uname -a`：
  `Linux localhost 5.10.30-Usually🍥-g7ede2 #1 SMP PREEMPT ...`
- 说明：`ro.build.display.id`/版本号那条线的“版本号显示作者”走不通，**作者放内核版本**。

---

## 9. 刷机脚本（Win11 风格 UI）

- 用 **WPF + PowerShell**（`flash_ui.ps1`），后台用 `Start-Job` 跑 fastboot，界面 300ms 定时器读
  `logs/flash_job.log` 与 `logs/flash_progress.txt`（`step|pct|text`）。
- **隐藏 cmd**：`launch_ui.vbs` → `WScript.Shell.Run "powershell ... -WindowStyle Hidden", 0, False`；
  bat 里 `start "" wscript //nologo ...`。
- **fastboot 调用要加超时**：`Start-Process` + `WaitForExit(ms)` + 超时 Kill；否则 `getvar` 会无限挂。
- 进度：解析 `Sending sparse 'super' k/N`；`-S 8388608`。
- 功能：实时日志、停止按钮、查看日志（打开 logs 目录）、失败弹窗（是否打开日志）、
  Root（Magisk/KernelSU Next/APatch 管理器下载 + 修补 boot）、防睡眠。
- **注意**：脚本被“打补丁”时容易产生**重复代码块**（root 准备/事件处理重复），会重复执行，
  每次改完要顺手 grep 一遍重复。
- **中文文件名** `一键刷机.bat` 上传 GitHub 会变成 `default.bat` → 只放在 zip 里，不单独上传。

---

## 10. 打包 / 发布（GitHub Release）

- ZIP 用 `ZIP_STORED`（raw，8GB 左右），排除 `logs/`；**打包前确认 `images/cos17_super.img` 在**。
- GitHub 单文件 2GB 限制 → **分卷 1900MB**（part01~04 各 1.99GB + 最后一块）。
- `gh release upload` 常报 **HTTP 408**（上传体超时）→ 写**重试循环**（按 part 重试 3~4 次、`--clobber`）。
- 版本历史：v1.3（enforcing 修复）→ v1.4（新脚本）→ v1.5（版本号作者，失败/删除）→
  **v1.6（内核版本作者，最终版）**；不完整/失败的 release 要删掉避免混淆。
- 发布后删本地 zip/分卷释放空间；**保留本地完整 zip**（如需要）。
- `git push` 被拒（远端有新提交）→ `git fetch`、本地 `reset --mixed origin/main` 后重提，
  这样能带上远端改动（当时是 README 教程）。

---

## 11. UniXNU（让小米 11 跑 iOS）试水经验

- 仓库：`UniXNU/UniXNU`（主）、`UniXNU/UniXNU-sheng`、`Sulee7z/UniXNU-venus`（venus 设备仓）。
- 设备仓 `bringup-066-reproducible` 分支里有 `repro/soc/sm8350` —— 拿它当 `local.toml` 的 soc 源：
  ```toml
  [[source]]
  kind = "soc"
  name = "sm8350"
  local = "../sm8350-soc"
  ```
- 步骤：`defconfig` → `status --json` → `fetch`（10 个源码源，475MB）→
  `ipsw fetch`（只拉需要的分段，26MB）→ `build kernel`。
- 工具链：`scripts/linux/setup-toolchain.py`（从源码编译 XNU 专用 clang，很慢，几小时）。
- **坑**：
  - 编译树放 `/mnt/d` 极慢（clang D 状态）→ 复制到 `/root/unixnu` 再用；
  - 复制后旧 build 目录里的 Makefile 还指向 `/mnt/d` → 删 `tree/build` 与 `tree/.cache/xnu-work` 重来；
  - 网络超时（git fetch llvm-project）→ 多重试几次；
  - venus 设备仓大量脚本硬编码 `/mnt/g/UniXNU-Port/...`；卡在
    `build-venus-platform-power.py`（缺作者本地的 reference `kernel.macho` + sha256 计划）；
    recipe 在 UniXNU-sheng 仓里有，但 reference 产物没有 → 需要作者提供 artifacts。
- 结论：XNU 本体能编译（bootstrap pass + archives 01~09 OK），但端到端 clean build 不成立，
  与 README 的 “clean-checkout end-to-end package build is not claimed” 一致。

---

## 12. 常用命令速查

```sh
# 挂载
mount -o loop /work/base/img/vendor.img /mnt/base_vendor
mount -o loop /work/base/img/odm.img    /mnt/base_odm
# xattr 写标签（odm）
bash fix_odm_xattrs.sh
# 重建 system / product
mkfs.erofs -zlz4hc -C65536 -T0 /work/out/v1/system.img /root/cos17-build/tree/system
bash /work/tools/check_sepolicy_and_build_product.sh
# super
python build_super_new.py
# 刷机（见第 4 节）
```
Windows 侧脚本：`D:\Xiaomi11\mi11-work\scripts\`（`build_super_new.py`、`zip_*.py`、`split_*.py`、
`upload_*.ps1`、`patch_kernel_author.py`、`patch_ui_*.py` 等）。

---

## 13. 仍未解决 / 待办

- ~~相机 HAL `CSLAcquireDeviceHW` 崩溃（黑屏）~~ → 已修复：清数据（见 README 相机修复一节）。
- 性能 HAL 的 Java 侧 `PerformanceManager` 取不到服务。
- 小布助手“定制应用”提示。
- 指纹 / 人脸不可用。
- UniXNU：缺作者本地 artifacts（reference kernel.macho）。

---

## 14. v1.7（2026-01-02）：刷机工具文件锁修复

- 现象：刷机到 super 235/1008 时报「文件 flash_progress.txt 正由另一进程使用」→ 刷机中断。
- 根因：`flash_ui.ps1` 界面定时器每 300ms 用 `Get-Content` 读进度/日志文件，后台 Job 同时用 `Set-Content`/`Add-Content` 写 → 文件锁冲突。
- 修复：读改用 `FileShare.ReadWrite` 共享读（`ReadShared`）；后台 `JLog`/`JProg` 写入加 8 次重试（120ms）。
- 同步：v1.6 release 资产 + 仓库 main（commit `ed6d265`）。

## 15. 救砖经验（fastbootd 起不来时）

- 现象：自定义 super 刷入后开不了机、fastbootd 也起不来（`getvar is-userspace` 一直 `no`）。
- 有效路径（bootloader 直刷）：
  `fastboot flash super cos17_super.img`（约 4 分钟）→ `flash boot`、`vendor_boot`、`dtbo`、
  `vbmeta --disable-verity --disable-verification` → `erase misc` → `reboot`。
- 实测这条路径能把 v1.6 救回来（fastbootd 不可用时的保底）。

## 16. SELinux sepolicy 重建的教训（未成功）

- 目的：修日志里的 avc 拒绝（system_app→perf HAL binder call、watchdog 读 binderfs 日志、system_app 找 OPPO hwservice）。
- 做法：lpunpack 拆 v1.6 super → 挂 product → 在 `product_sepolicy.cil` 追加 3 条 allow → `mkfs.erofs` 重建 product → 重新 lpmake super。
- 检查：`secilc -c 31/32/33` 编译都通过（~1.95MB）。
- 结果：刷入后**开不了机**（重启回 fastboot）；已回退 v1.6。
- 推测：policy 本身没问题，问题在 product 镜像重建环节（`cp -a` 从 erofs 挂载点复制可能丢 xattr/权限，或 mkfs.erofs 参数不一致）。
- 改进方向：用 `dump.erofs` 对比新旧镜像的文件清单/xattr；或在原 product 挂载点做 overlay 后重建；或改 system_ext。
- 另外：v1.6 是 **user build**，SELinux 策略在 build 时用 secilc 预编译（`/odm/etc/selinux/precompiled_sepolicy`），
  改 `.cil` 是否生效要先确认运行时加载的是预编译还是现场编译。

## 17. mars（小米11 Pro）盲包尝试（未完成）

- 没有真机**不建议做盲包**：做出来大概率开不了机，没人调。
- 做了的：LOS 23.2 mars（20261209）→ 提 vendor/odm/vendor_dlkm；从 v1.6 super 拆 system/system_ext/product；
  patch boot（5.4.302→5.10.30-Usually🍥-g7ede2）、vendor_boot EROFS；lpmake 8.16GB super；改打包脚本。
- 卡在：磁盘空间不足 + 无真机验证 → 暂停并删除。

## 18. 磁盘空间管理

- `lpmake` 稀疏 super 输出 8GB 需要约 **2× 空间**（峰值 ~16GB）。
- D 盘满会导致 WSL vhdx 写失败（`Input/output error` / `E_UNEXPECTED`）、镜像复制损坏（mount 报 `Structure needs cleaning`）——
  复制大文件后建议校验大小/哈希。
- WSL 卡住时 `wsl --shutdown` 再开可恢复；vhdx 的 `diskpart compact` 对稀疏盘无效。

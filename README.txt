ColorOS 17 (Android 17) for 小米11 (venus) — v1.2 完整线刷包

【怎么刷】
 1) 手机解锁 Bootloader 后：关机 -> 按住 音量下 + 电源 进入 fastboot（兔子画面）
 2) 用数据线连电脑，插好后别拔
 3) 双击 一键刷机.bat 或 flash-ui.bat 打开图形界面（Win11 风格）
    -- 也可以双击 flash.bat 用命令行版
 4) 等它跑完自动重启；首次开机 2-4 分钟

【目录结构】
 一键刷机.bat / flash-ui.bat      图形界面启动器（推荐）
 flash.bat                       命令行版
 scripts\flash_ui.ps1            刷机界面（WPF / Win11 风格）
 images\cos17_super.img          完整 super（system/system_ext/product/vendor/odm/vendor_dlkm）
 images\boot-510.img             boot
 images\vendor_boot-erofs.img    vendor_boot
 images\dtbo.img                 dtbo
 images\vbmeta.img               vbmeta（脚本自动 --disable-verity --disable-verification）
 tools\fastboot.exe + dll        刷机工具
 logs\                           运行日志 / 错误日志（error.log）

【说明】
 - 脚本自动检测并切到 fastbootd 再刷，super 用 8MB 分块（更稳）
 - 默认清空数据（userdata/metadata），界面里可取消勾选
 - 刷机中不要拔线；界面会禁用按钮、置顶窗口、阻止系统睡眠
 - 出错看 logs\error.log 和 logs\flash_job.log
 - 卡在 fastboot 进不了 fastbootd：fastboot set_active a 后再试
 - 刷机中途 USB 断开：换数据线 / 插后面板 USB 2.0 口 重试

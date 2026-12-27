@echo off
chcp 936 >nul
cd /d "%~dp0"
setlocal enabledelayedexpansion
title ColorOS 17 (Android 17) for Xiaomi Mi 11 (venus)

if not exist "%~dp0logs" mkdir "%~dp0logs"

echo ============================================================
echo  ColorOS 17 (Android 17) for 小米11 (venus) 一键刷机
echo  适用: M2011K2C / 已解锁 Bootloader
echo ============================================================
echo.

set "FB=tools\fastboot.exe"
if not exist "%~dp0tools\fastboot.exe" set "FB=fastboot"

echo [1/6] 查找手机 (fastboot)...
%FB% devices | findstr /i "fastboot" >nul
if errorlevel 1 (
  echo.
  echo   没检测到手机，请先：关机 - 按住 音量下 + 电源 进入 fastboot(兔子画面) - 插 USB
  echo   正在等待设备，最多约 2 分钟...
  set /a n=0
:waitloop
  ping -n 2 127.0.0.1 >nul
  %FB% devices | findstr /i "fastboot" >nul
  if not errorlevel 1 goto :found
  set /a n+=1
  if %n% lss 60 goto :waitloop
  echo   [错误] 等待超时，退出。
  echo [%date% %time%] 等待 fastboot 设备超时 >> "%~dp0logs\error.log"
  pause
  exit /b 1
)
:found
echo   OK
echo.

echo [2/6] 切换到 fastbootd ...
%FB% reboot fastboot >nul 2>&1
ping -n 14 127.0.0.1 >nul

echo [3/6] 刷入启动链 (boot / vendor_boot / dtbo / vbmeta) ...
%FB% set_active a
%FB% flash boot "images\boot-510.img" || goto :fail
%FB% flash vendor_boot "images\vendor_boot-erofs.img" || goto :fail
%FB% flash dtbo "images\dtbo.img" || goto :fail
%FB% --disable-verity --disable-verification flash vbmeta "images\vbmeta.img"
%FB% erase misc

if not exist "images\cos17_super.img" (
  if not exist "images\cos17_super.img.part01" (
    echo [错误] 找不到 images\cos17_super.img 或分卷
    pause
    exit /b 1
  )
  echo [4/6] 合并 super 分卷 ...
  powershell -NoProfile -ExecutionPolicy Bypass -Command "$o=[IO.File]::Open('images\cos17_super.img','Create'); Get-ChildItem 'images\cos17_super.img.part*' | Sort-Object Name | ForEach-Object { $i=[IO.File]::OpenRead($_.FullName); $i.CopyTo($o); $i.Close() }; $o.Close()"
  if errorlevel 1 ( echo 合并失败 & pause & exit /b 1 )
)

echo [5/6] 刷入 super (约 8GB，3-6 分钟，请勿拔线) ...
%FB% -S 8388608 flash super "images\cos17_super.img" || goto :fail

echo [6/6] 清空数据 + 重启 ...
%FB% erase userdata
%FB% erase metadata
%FB% set_active a
%FB% reboot
echo.
echo ============================================================
echo  刷机完成！首次开机约 2-4 分钟，请耐心等待
echo ============================================================
pause
exit /b 0

:fail
echo.
echo [失败] 刷机出错。日志见 logs\error.log，请检查 USB 连接/数据线后重试。
echo [%date% %time%] 刷机失败 (见上方 fastboot 输出) >> "%~dp0logs\error.log"
pause
exit /b 1

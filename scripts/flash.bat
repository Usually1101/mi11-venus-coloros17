@echo off
chcp 936 >nul
title ColorOS 17 (Android 17) for Xiaomi Mi 11 (venus) - 一键刷机
setlocal
cd /d "%~dp0"

echo ============================================================
echo   小米11 (venus) ColorOS 17 (Android 17) 一键刷机脚本
echo   适用: M2011K2C / 已解锁 Bootloader / 需要 fastboot
echo ============================================================
echo.

if exist fastboot.exe (set "FB=fastboot.exe") else (set "FB=fastboot")

if not exist cos17_super.img (
  if not exist cos17_super.img.part01 (
    echo [错误] 找不到 cos17_super.img 或分卷 cos17_super.img.part01
    echo 请把 super 分卷文件放在本脚本同一目录
    pause & exit /b 1
  )
  echo [1/6] 合并 super 分卷...
  powershell -NoProfile -ExecutionPolicy Bypass -Command "$o=[IO.File]::Open((Join-Path (Get-Location) 'cos17_super.img'),'Create'); Get-ChildItem (Join-Path (Get-Location) 'cos17_super.img.part*') | Sort-Object Name | ForEach-Object { $i=[IO.File]::OpenRead($_.FullName); $i.CopyTo($o); $i.Close() }; $o.Close()"
  if errorlevel 1 ( echo 合并失败 & pause & exit /b 1 )
)

echo [2/6] 检查设备...
%FB% devices | findstr /i fastboot >nul
if errorlevel 1 (
  echo [错误] 没有检测到 fastboot 设备（手机需在 fastboot 模式并已解锁）
  pause & exit /b 1
)

echo [3/6] 刷入 boot 链...
%FB% set_active a
%FB% flash boot_a boot-510.img || goto :fail
%FB% flash vendor_boot_a vendor_boot-erofs.img || goto :fail
%FB% flash dtbo_a dtbo.img || goto :fail
%FB% --disable-verity --disable-verification flash vbmeta_a vbmeta.img
%FB% erase misc

echo [4/6] 刷入 super（约 8 GB，3-8 分钟，请勿拔线）...
%FB% flash super cos17_super.img || goto :fail

echo [5/6] 清空数据（首次安装必须）...
%FB% erase userdata
%FB% erase metadata

echo [6/6] 收尾重启...
%FB% set_active a
%FB% reboot

echo.
echo ============================================================
echo   刷机完成！首次开机约 2-4 分钟，请耐心等待
echo ============================================================
pause
exit /b 0

:fail
echo.
echo [错误] 刷入失败，请检查数据线/USB口/驱动后重试
pause
exit /b 1

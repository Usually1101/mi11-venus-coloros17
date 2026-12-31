@echo off
chcp 936 >nul
cd /d "%~dp0"
if exist "%~dp0scripts\flash_ui.ps1" (
  if exist "%~dp0scripts\launch_ui.vbs" (
    start "" "%SystemRoot%\System32\wscript.exe" //nologo "%~dp0scripts\launch_ui.vbs"
  ) else (
    start "" powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "%~dp0scripts\flash_ui.ps1"
  )
) else (
  call "%~dp0flash.bat"
)

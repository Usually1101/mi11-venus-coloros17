@echo off
chcp 936 >nul
cd /d "%~dp0"
if exist "%~dp0flash_ui.ps1" (
  powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0flash_ui.ps1"
) else (
  echo flash_ui.ps1 not found next to this bat
  pause
)

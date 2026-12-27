@echo off
chcp 936 >nul
cd /d "%~dp0"
if exist "%~dp0scripts\flash_ui.ps1" (
  powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\flash_ui.ps1"
) else (
  call "%~dp0flash.bat"
)

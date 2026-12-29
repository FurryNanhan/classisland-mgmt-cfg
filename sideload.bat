@echo off

REM （记得保持与ps1处于同一目录）当出现直接运行ps1时不成功可运行该脚本
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0apply-time-offset.ps1"
@echo off
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\starten.ps1" -Demos %*
if errorlevel 1 pause

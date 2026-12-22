@echo off
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\starten.ps1" -Neu %*
if errorlevel 1 pause

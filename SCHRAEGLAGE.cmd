@echo off
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\starten.ps1" -Projekt prototyp\schraeglage %*
if errorlevel 1 pause

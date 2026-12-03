@echo off
cd /d "%~dp0"
powershell -ExecutionPolicy Bypass -File "scripts\sync_from_originals.ps1"
pause

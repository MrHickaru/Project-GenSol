@echo off
cd /d "%~dp0"
powershell -ExecutionPolicy Bypass -File "scripts\launch_gensol.ps1"

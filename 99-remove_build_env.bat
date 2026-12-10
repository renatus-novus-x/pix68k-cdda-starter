@echo off
rem Remove the pix68k build environment (work\src, work\bin, MSYS2).
rem See tools\remove_build_env.ps1.
cd /d %~dp0
powershell -NoProfile -ExecutionPolicy Bypass -File tools\remove_build_env.ps1
pause

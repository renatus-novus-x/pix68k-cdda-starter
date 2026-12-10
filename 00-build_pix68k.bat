@echo off
rem Build pix68k for Windows (MSYS2 UCRT64, no Visual Studio needed)
rem and place it in work\bin\. See tools\build_pix68k.ps1.
cd /d %~dp0
powershell -NoProfile -ExecutionPolicy Bypass -File tools\build_pix68k.ps1
if errorlevel 1 (
    echo Build failed.
    pause
    exit /b 1
)
echo Done. Run 01-start.bat to play.
pause

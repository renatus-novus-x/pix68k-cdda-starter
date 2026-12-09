@echo off
rem pix68k-cdda-starter: fetch, build, and launch (Windows).
rem Uses only tools built into Windows 10/11: PowerShell, curl.exe, tar.exe.
rem No Python.
setlocal
cd /d %~dp0

powershell -NoProfile -ExecutionPolicy Bypass -File tools\fetch.ps1
if errorlevel 1 exit /b 1
powershell -NoProfile -ExecutionPolicy Bypass -File tools\make_hdd.ps1 -Staging work\staging -Out work\CDDA.HDS
if errorlevel 1 exit /b 1

(
echo [system]
echo model = x68030
echo.
echo [cpu]
echo type = 68030
echo.
echo [rom]
echo ipl = rom/IPLROM30.DAT
echo cg = rom/CGROM.DAT
echo.
echo [ram]
echo size = 4
echo.
echo [scsi]
echo sc0 = CDDA.HDS
echo cd = ../cdda/CDDA_TEST_MIXED.cue
echo cd_id = 6
) > work\pix68k.cfg

if not exist work\rom\CGROM.DAT (
    echo work\rom\CGROM.DAT is missing. See docs\guide.md first.
    exit /b 1
)

if defined PIX68K (set BIN=%PIX68K%) else (set BIN=work\bin\pix68k.exe)
if not exist "%BIN%" (
    echo pix68k binary not found: %BIN%
    echo Set PIX68K to its path, or download a build from GitHub Actions
    echo (pix68k (Windows) workflow artifact pix68k-windows).
    exit /b 1
)
echo starting pix68k ...
"%BIN%" -c work\pix68k.cfg

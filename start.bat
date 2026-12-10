@echo off
rem pix68k-cdda-starter: fetch, build, and launch (Windows).
rem Uses only tools built into Windows 10/11: PowerShell, curl.exe, tar.exe.
rem No Python.
setlocal
cd /d %~dp0

powershell -NoProfile -ExecutionPolicy Bypass -File tools\fetch.ps1
if errorlevel 1 exit /b 1
powershell -NoProfile -ExecutionPolicy Bypass -File tools\make_hdd.ps1 -Staging work\staging -Out work\HD00_1024_CDDA.HDS
if errorlevel 1 exit /b 1

> work\pix68k.cfg echo cpu=68030
>> work\pix68k.cfg echo ram=4
>> work\pix68k.cfg echo sc0=HD00_1024_CDDA.HDS
>> work\pix68k.cfg echo cd=../cdda/CD60_TEST.CUE
>> work\pix68k.cfg echo cd_id=6

if not exist work\rom\CGROM.DAT (
    echo work\rom\CGROM.DAT is missing. See docs\guide.md first.
    exit /b 1
)

if defined PIX68K (set BIN=%PIX68K%) else (set BIN=work\bin\pix68k.exe)
if not exist "%BIN%" (
    echo pix68k binary not found: %BIN%
    echo Set PIX68K to its path, or build pix68k following the
    echo workflow file .github/workflows/build-pix68k-windows.yml.
    exit /b 1
)
echo starting pix68k ...
"%BIN%" --config work\pix68k.cfg -r work\rom

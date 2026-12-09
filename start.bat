@echo off
rem pix68k-cdda-starter: fetch everything, build the HDD image, and boot.
rem Re-running is safe: downloads are cached under work\.
setlocal
cd /d %~dp0

where py >nul 2>&1 && (set PY=py -3) || (set PY=python)
%PY% --version >nul 2>&1 || (
    echo Python 3 is required but was not found.
    echo Install it from https://www.python.org/ and run start.bat again.
    pause
    exit /b 1
)

%PY% tools\fetch.py || goto :err
%PY% tools\make_hdd.py --staging work\staging --out work\CDDA.HDS || goto :err

> work\pix68k.cfg echo cpu=68030
>>work\pix68k.cfg echo sc0=CDDA.HDS
>>work\pix68k.cfg echo cd=../cdda/CDDA_TEST_MIXED.cue
>>work\pix68k.cfg echo cd_id=6

if not exist work\rom\CGROM.DAT (
    echo.
    echo CGROM.DAT is missing. The X68000 CG ROM ^(font ROM^) is not
    echo freely distributed, so this kit cannot download it.
    echo Dump it from your own machine and place it at:
    echo   %CD%\work\rom\CGROM.DAT
    echo then run start.bat again.
    pause
    exit /b 1
)

set PIX=
if defined PIX68K set PIX=%PIX68K%
if not defined PIX if exist pix68k.exe set PIX=pix68k.exe
if not defined PIX (
    where pix68k >nul 2>&1 && set PIX=pix68k
)
if not defined PIX (
    echo.
    echo pix68k.exe not found. Get one from this repository's GitHub
    echo Actions artifacts ^(build-pix68k-*^) or from the x68k-xvi fork
    echo releases, place pix68k.exe ^(and SDL2.dll^) next to this
    echo script ^(or set the PIX68K environment variable^), and run
    echo start.bat again.
    pause
    exit /b 1
)

echo starting pix68k...
%PIX% --config work\pix68k.cfg -r work\rom
exit /b 0

:err
echo.
echo setup failed. See the message above.
pause
exit /b 1

# Build pix68k (x68k-xvi fork, windows-release branch) for Windows and
# place pix68k.exe + SDL2.dll + SDL3.dll + libiconv-2.dll in work\bin\, where 01-start.bat looks for
# them. The steps mirror .github/workflows/build-pix68k-windows.yml.
#
# Visual Studio is NOT required. The build uses the MSYS2 UCRT64
# toolchain (MinGW-w64 GCC). If MSYS2 is not installed yet, this
# script installs it via winget when available.

$ErrorActionPreference = "Stop"
Set-Location (Join-Path $PSScriptRoot "..")

# --- Locate or install MSYS2 -------------------------------------------
$msys2 = $null
foreach ($cand in @("C:\msys64", "C:\tools\msys64", "$env:LOCALAPPDATA\msys64")) {
    if (Test-Path (Join-Path $cand "usr\bin\bash.exe")) { $msys2 = $cand; break }
}
if (-not $msys2) {
    $winget = Get-Command winget -ErrorAction SilentlyContinue
    if ($winget) {
        Write-Host "Installing MSYS2 via winget..."
        winget install --id MSYS2.MSYS2 -e --accept-source-agreements --accept-package-agreements
        $msys2 = "C:\msys64"
    }
}
if (-not $msys2 -or -not (Test-Path (Join-Path $msys2 "usr\bin\bash.exe"))) {
    Write-Host "MSYS2 was not found. Install it from https://www.msys2.org/ (default path C:\msys64), then run this script again."
    exit 1
}
$bash = Join-Path $msys2 "usr\bin\bash.exe"

function Invoke-Msys2([string]$script, [switch]$IgnoreExit) {
    $tmp = Join-Path $env:TEMP ("pix68k-msys2-" + [guid]::NewGuid().ToString("N") + ".sh")
    [System.IO.File]::WriteAllText($tmp, ($script -replace "`r`n", "`n"))
    & $bash -lc "bash '$($tmp.Replace('\', '/'))'"
    $code = $LASTEXITCODE
    Remove-Item $tmp -ErrorAction SilentlyContinue
    if (-not $IgnoreExit -and $code -ne 0) { throw "MSYS2 step failed with exit code $code" }
}

# --- Phase 1: MSYS2 system update ---------------------------------------
# On a fresh MSYS2 install, the first core update (bash, msys2-runtime,
# pacman, ...) force-closes every MSYS2 process, including this script's
# shell, to complete. That termination is expected and counts as
# success, so run the update in its own invocations and ignore the exit
# code. Two passes: the second finishes anything left over.
$updateScript = @"
export MSYSTEM=UCRT64
source /etc/profile >/dev/null 2>&1 || true
pacman -Syu --noconfirm
"@
Write-Host "Updating MSYS2 (first pass)..."
Invoke-Msys2 $updateScript -IgnoreExit
Write-Host "Updating MSYS2 (second pass)..."
Invoke-Msys2 $updateScript -IgnoreExit

# --- Phase 2: packages, clone, build ------------------------------------
# Repo root in MSYS2 form (C:\path -> /c/path)
$rootWin = (Get-Location).Path
$rootMsys = "/" + $rootWin.Substring(0, 1).ToLower() + $rootWin.Substring(2).Replace("\", "/")

$buildScript = @"
set -e
export MSYSTEM=UCRT64
source /etc/profile >/dev/null 2>&1 || true
pacman -S --needed --noconfirm git mingw-w64-ucrt-x86_64-gcc mingw-w64-ucrt-x86_64-cmake mingw-w64-ucrt-x86_64-ninja mingw-w64-ucrt-x86_64-SDL2
cd "$rootMsys"
mkdir -p work/bin work/src
if [ ! -d work/src/pix68k/.git ]; then
  git clone --depth 1 --branch windows-release https://github.com/x68k-xvi/pix68k.git work/src/pix68k
else
  # Update an existing clone to the latest windows-release commit.
  git -C work/src/pix68k fetch --depth 1 origin windows-release
  git -C work/src/pix68k reset --hard FETCH_HEAD
fi
cmake -S work/src/pix68k -B work/src/build -G Ninja -DCMAKE_BUILD_TYPE=Release -DPIX68K_REQUIRE_SDL2=ON
cmake --build work/src/build -j
cp work/src/build/pix68k.exe work/bin/
cp /ucrt64/bin/SDL2.dll work/bin/
cp /ucrt64/bin/SDL3.dll work/bin/
cp /ucrt64/bin/libiconv-2.dll work/bin/
echo "Built: work/bin/pix68k.exe"
"@
Write-Host "Installing packages and building pix68k..."
Invoke-Msys2 $buildScript

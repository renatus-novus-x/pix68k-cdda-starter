# Remove the pix68k build environment set up by 00-build_pix68k.bat:
#   - work\src (pix68k source and build tree) and work\bin (binaries)
#   - MSYS2 itself, if it was installed via winget
# Nothing else on the system was touched by the build scripts.

$ErrorActionPreference = "Stop"
Set-Location (Join-Path $PSScriptRoot "..")

$ans = Read-Host "Remove work\src and work\bin? [y/N]"
if ($ans -match "^[yY]") {
    foreach ($d in @("work\src", "work\bin")) {
        if (Test-Path $d) {
            Remove-Item $d -Recurse -Force
            Write-Host "Removed $d"
        }
    }
} else {
    Write-Host "Skipped work\src / work\bin."
}

$msys2 = $null
foreach ($cand in @("C:\msys64", "C:\tools\msys64", "$env:LOCALAPPDATA\msys64")) {
    if (Test-Path (Join-Path $cand "usr\bin\bash.exe")) { $msys2 = $cand; break }
}
if ($msys2) {
    $ans = Read-Host "Uninstall MSYS2 ($msys2)? [y/N]"
    if ($ans -match "^[yY]") {
        $winget = Get-Command winget -ErrorAction SilentlyContinue
        if ($winget) {
            winget uninstall --id MSYS2.MSYS2 -e
        }
        if (Test-Path $msys2) {
            $uninstaller = Join-Path $msys2 "uninstall.exe"
            if (Test-Path $uninstaller) {
                Write-Host "Running the MSYS2 uninstaller..."
                Start-Process $uninstaller -Wait
            }
        }
        if (Test-Path $msys2) {
            Write-Host "MSYS2 is still present at $msys2. Close all MSYS2 windows and delete the folder manually."
        } else {
            Write-Host "MSYS2 uninstalled."
        }
    } else {
        Write-Host "Skipped MSYS2 uninstall."
    }
} else {
    Write-Host "MSYS2 not found; nothing to uninstall."
}

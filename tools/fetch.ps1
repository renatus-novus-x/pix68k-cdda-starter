# Download and stage everything pix68k-cdda-starter needs (Windows).
#
# Downloads (all free distributions, fetched from their official sources):
#   - Human68k 3.02 system files   X68000 LIBRARY (Sharp free release)
#   - IPLROM30.DAT (X68030 IPL ROM) X68000 LIBRARY (Sharp free release)
#   - CDDRV.SYS 0.09 (CD-ROM driver, CD-DA capable)  Vector
#   - CDC 1.10 + CDCLUN (CD player)                  TNB Seisakusho
#
# CGROM.DAT is NOT freely distributed anywhere. If it is missing, a
# substitute font ROM is generated from the Shinonome fonts (public
# domain) by tools/gen_cgrom.ps1; a real dump placed in rom/ always
# takes priority and is never overwritten.
#
# Uses only tools built into Windows 10/11: curl.exe and tar.exe.
$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent (Split-Path -Parent $PSCommandPath)
$Work = Join-Path $Root "work"
$Dl   = Join-Path $Work "dl"
$Stg  = Join-Path $Work "staging"
$Rom  = Join-Path $Work "rom"
$UA   = "Mozilla/5.0 (pix68k-cdda-starter fetch)"

$Urls = [ordered]@{
    "HUMAN302.LZH" = "http://retropc.net/x68000/software/sharp/human302/HUMAN302.LZH"
    "X68BIOS3.LZH" = "http://retropc.net/x68000/software/sharp/x68bios/X68BIOS3.LZH"
    "CDC110F.LZH"  = "https://xn--tnb-k69dq77f996c.com/FSW/CDC110F.LZH"
    "CDCLUN70.LZH" = "https://xn--tnb-k69dq77f996c.com/FSW/CDCLUN70.LZH"
}
$VectorPage = "https://www.vector.co.jp/download/file/x68/hardware/fh037596.html"

function Download($Url, $Dest) {
    if ((Test-Path $Dest) -and (Get-Item $Dest).Length -gt 0) {
        Write-Host "have $(Split-Path -Leaf $Dest)"; return
    }
    Write-Host "fetch $Url"
    & curl.exe -fL -A $UA -o $Dest $Url
    if ($LASTEXITCODE -ne 0) { throw "curl failed: $Url" }
}

function Fetch-Vector {
    $dest = Join-Path $Dl "cddrv009.lzh"
    if ((Test-Path $dest) -and (Get-Item $dest).Length -gt 0) {
        Write-Host "have cddrv009.lzh"; return
    }
    Write-Host "fetch $VectorPage"
    $jar  = Join-Path $Dl "cookies.txt"
    $page = Join-Path $Dl "vector-page.html"
    & curl.exe -fsL -A $UA -c $jar -o $page $VectorPage
    if ($LASTEXITCODE -ne 0) { throw "curl failed: $VectorPage" }
    $html = Get-Content $page -Raw
    $m = [regex]::Match($html, 'https://ftp\.vector\.co\.jp/dlgw\.php\?pm=[^"'']+')
    if (-not $m.Success) {
        throw "could not find Vector download URL; download cddrv009.lzh manually from $VectorPage"
    }
    & curl.exe -fL -A $UA -b $jar -e $VectorPage -o $dest $m.Value
    if ($LASTEXITCODE -ne 0) { throw "curl failed: vector archive" }
    $head = [System.Text.Encoding]::ASCII.GetString([IO.File]::ReadAllBytes($dest)[0..63])
    if ($head -notmatch "-lh") {
        Remove-Item $dest
        throw "Vector download did not return an LZH archive; download cddrv009.lzh manually from $VectorPage"
    }
    Write-Host "have cddrv009.lzh"
}

function Extract($Archive, $DestDir) {
    New-Item -ItemType Directory -Force $DestDir | Out-Null
    Write-Host "extract $(Split-Path -Leaf $Archive) with tar"
    & tar.exe -xf $Archive -C $DestDir
    if ($LASTEXITCODE -ne 0) { throw "tar failed: $Archive" }
}

function Find-File($Base, $Want) {
    Get-ChildItem $Base -Recurse -File |
        Where-Object { $_.Name.ToLower() -eq $Want } |
        Select-Object -First 1
}

foreach ($d in $Dl, $Stg, $Rom) { New-Item -ItemType Directory -Force $d | Out-Null }
foreach ($name in $Urls.Keys) { Download $Urls[$name] (Join-Path $Dl $name) }
Fetch-Vector

$Tmp = Join-Path $Work "extract"
$jobs = @(
    @{ Arc = "HUMAN302.LZH"; Dest = (Join-Path $Stg "human"); Copy = $null },
    @{ Arc = "cddrv009.lzh"; Dest = (Join-Path $Tmp "cddrv"); Copy = @("cddrv.sys", "cddrv.sys") },
    @{ Arc = "CDC110F.LZH";  Dest = (Join-Path $Tmp "cdc");   Copy = @("cdc.x", "cdc.x") },
    @{ Arc = "CDCLUN70.LZH"; Dest = (Join-Path $Tmp "cdclun"); Copy = @("cdclun.x", "cdclun.x") },
    @{ Arc = "X68BIOS3.LZH"; Dest = (Join-Path $Tmp "ipl30"); Copy = $null }
)
foreach ($job in $jobs) {
    if ($job.Copy) {
        $target = Join-Path $Stg $job.Copy[1]
        if (Test-Path $target) { continue }
    } elseif ((Test-Path $job.Dest) -and (Get-ChildItem $job.Dest)) { continue }
    Extract (Join-Path $Dl $job.Arc) $job.Dest
    if ($job.Copy) {
        $src = Find-File $job.Dest $job.Copy[0]
        if (-not $src) { throw "file not found in $($job.Arc): $($job.Copy[0])" }
        Copy-Item $src.FullName (Join-Path $Stg $job.Copy[1])
        Write-Host "staged $($job.Copy[1])"
    }
}

$ipl = Find-File (Join-Path $Tmp "ipl30") "iplrom30.dat"
if ($ipl -and -not (Test-Path (Join-Path $Rom "IPLROM30.DAT"))) {
    Copy-Item $ipl.FullName (Join-Path $Rom "IPLROM30.DAT")
    Write-Host "staged rom/IPLROM30.DAT"
}

$cgromPath = Join-Path $Rom "CGROM.DAT"
if (Test-Path $cgromPath) {
    Write-Host "have rom/CGROM.DAT"
} else {
    $gen = Join-Path $PSScriptRoot "gen_cgrom.ps1"
    try {
        & powershell -NoProfile -ExecutionPolicy Bypass -File $gen -Work $Work -Out $cgromPath
    } catch {
        Write-Host "substitute CGROM generation failed: $_"
    }
    if (-not (Test-Path $cgromPath)) {
        Write-Host ""
        Write-Host "NOTE: rom/CGROM.DAT is missing and substitute generation failed."
        Write-Host "The X68000 CG ROM (font ROM) is not freely distributed."
        Write-Host "Dump it from your own machine and place it at:"
        Write-Host "  $cgromPath"
    }
}
Write-Host "fetch done."

# Generate a substitute CGROM.DAT from the Shinonome font family (Windows).
#
# The real X68000 CG ROM (font ROM) is not freely distributed, so this
# kit cannot bundle it. Instead, at setup time this script downloads
# the Shinonome font family (public domain, The Electronic Font Open
# Laboratory / efont project) and builds a CGROM.DAT with the same
# layout as the real ROM. Glyph shapes differ from the real hardware
# font, but every size the X68000 uses is covered.
#
# Layout follows XEiJ (X68000 Emulator in Java by Makoto Kamada,
# http://stdkmd.net/xeij/), XEiJ.java FNT_ADDRESS_* constants and its
# romCreateFont() packing (each row MSB-first, left-aligned,
# ceil(width/8) bytes per row):
#     0x00000  kanji 16x16   shnmk16.bdf as-is
#     0x3A000  ANK 8x8       shnm8x16r.bdf, vertical shrink
#     0x3A800  ANK 8x16      shnm8x16r.bdf as-is
#     0x3B800  ANK 12x12     shnm6x12r.bdf, horizontal x2
#     0x3D000  ANK 12x24     shnm8x16r.bdf, x1.5
#     0x40000  kanji 24x24   shnmk16.bdf, x1.5
# Kanji order: ku 1-8, then ku 16-84, 94 ten each (ku 9-15 skipped).
#
# Font source:
#     http://openlab.ring.gr.jp/efont/dist/shinonome/shinonome-0.9.11p1.tar.bz2
#     (Shinonome Font Family, public domain.)
# Fallback (same BDF files, byte-identical, repacked as gzip):
#     http://archive.ubuntu.com/ubuntu/pool/universe/x/xfonts-shinonome/xfonts-shinonome_0.9.11.orig.tar.gz
#     Windows 10's tar.exe cannot unpack .tar.bz2 (it needs an external
#     bzip2 program), while its gzip support is built in, so the script
#     falls back to the gzip archive when the bzip2 one fails.
#
# Usage:
#     powershell -File gen_cgrom.ps1 -Work DIR -Out FILE
param([Parameter(Mandatory=$true)][string]$Work,
      [Parameter(Mandatory=$true)][string]$Out)
$ErrorActionPreference = "Stop"

$ArchiveUrl  = "http://openlab.ring.gr.jp/efont/dist/shinonome/shinonome-0.9.11p1.tar.bz2"
$ArchiveName = "shinonome-0.9.11p1.tar.bz2"
$GzUrl       = "http://archive.ubuntu.com/ubuntu/pool/universe/x/xfonts-shinonome/xfonts-shinonome_0.9.11.orig.tar.gz"
$GzName      = "xfonts-shinonome_0.9.11.orig.tar.gz"
$CGROM_SIZE  = 0xC0000

function Find-FontsDir {
    $root = Join-Path $Work "fonts"
    if (-not (Test-Path $root)) { return $null }
    $hit = Get-ChildItem -Path $root -Recurse -Filter "shnmk16.bdf" -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($hit) { return $hit.Directory.FullName }
    return $null
}

function Ensure-Fonts {
    $found = Find-FontsDir
    if ($found) { Write-Host "have Shinonome fonts"; return $found }
    $dl = Join-Path $Work "dl"
    $fontsRoot = Join-Path $Work "fonts"
    New-Item -ItemType Directory -Force $dl, $fontsRoot | Out-Null
    # 1) efont .tar.bz2 (needs a tar with bzip2 support; fine on Windows 11)
    $archive = Join-Path $dl $ArchiveName
    if (-not (Test-Path $archive) -or (Get-Item $archive).Length -eq 0) {
        Write-Host "fetch $ArchiveUrl"
        & curl.exe -fL -o $archive $ArchiveUrl
        if ($LASTEXITCODE -ne 0) { throw "curl failed: $ArchiveUrl" }
    }
    Write-Host "extract Shinonome fonts"
    $eap = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    & tar.exe -xf $archive -C $fontsRoot 2>$null
    $ErrorActionPreference = $eap
    $found = Find-FontsDir
    if ($found) { return $found }
    # 2) Fallback: Ubuntu source archive (.tar.gz, same BDF files).
    #    Windows 10's tar.exe shells out to an external bzip2 program for
    #    .tar.bz2 and fails when it is missing; gzip is built in.
    Write-Host "tar could not unpack the bzip2 archive; trying the gzip source archive"
    $gz = Join-Path $dl $GzName
    if (-not (Test-Path $gz) -or (Get-Item $gz).Length -eq 0) {
        Write-Host "fetch $GzUrl"
        & curl.exe -fL -o $gz $GzUrl
        if ($LASTEXITCODE -ne 0) { throw "curl failed: $GzUrl" }
    }
    Write-Host "extract Shinonome fonts (gzip archive)"
    & tar.exe -xf $gz -C $fontsRoot
    if ($LASTEXITCODE -ne 0) { throw "tar failed: $gz" }
    $found = Find-FontsDir
    if (-not $found) { throw "Shinonome extraction failed" }
    $found
}

function Parse-Bdf([string]$Path) {
    $lines = [IO.File]::ReadAllLines($Path)
    $fbb = @(0, 0, 0, 0)
    $glyphs = @{}
    $i = 0
    while ($i -lt $lines.Length) {
        $line = $lines[$i]
        if ($line.StartsWith("FONTBOUNDINGBOX")) {
            $p = $line.Split(" ", [StringSplitOptions]::RemoveEmptyEntries)
            $fbb = @([int]$p[1], [int]$p[2], [int]$p[3], [int]$p[4])
        } elseif ($line.StartsWith("STARTCHAR")) {
            $encoding = $null; $bbx = $null; $rowsHex = @()
            $i++
            while ($i -lt $lines.Length -and -not $lines[$i].StartsWith("ENDCHAR")) {
                $cur = $lines[$i]
                if ($cur.StartsWith("ENCODING")) {
                    $encoding = [int]$cur.Split(" ", [StringSplitOptions]::RemoveEmptyEntries)[1]
                } elseif ($cur.StartsWith("BBX")) {
                    $p = $cur.Split(" ", [StringSplitOptions]::RemoveEmptyEntries)
                    $bbx = @([int]$p[1], [int]$p[2], [int]$p[3], [int]$p[4])
                } elseif ($cur.StartsWith("BITMAP")) {
                    $i++
                    while ($i -lt $lines.Length -and -not $lines[$i].StartsWith("ENDCHAR")) {
                        $rowsHex += $lines[$i].Trim(); $i++
                    }
                    break
                }
                $i++
            }
            if ($null -ne $encoding -and $encoding -ge 0 -and $null -ne $bbx) {
                $w = $bbx[0]; $h = $bbx[1]
                $bytesPerRow = [int][Math]::Ceiling($w / 8)
                $rows = New-Object long[] $h
                for ($y = 0; $y -lt $h -and $y -lt $rowsHex.Length; $y++) {
                    $hex = $rowsHex[$y].PadRight($bytesPerRow * 2, "0")
                    $val = [Convert]::ToInt64($hex, 16)
                    $rows[$y] = $val -shr ($bytesPerRow * 8 - $w)
                }
                $glyphs[$encoding] = @{ W = $w; H = $h; Xoff = $bbx[2]; Yoff = $bbx[3]; Rows = $rows }
            }
        }
        $i++
    }
    @{ Fbb = $fbb; Glyphs = $glyphs }
}

function Get-Cell($Bdf, $Code) {
    $fw = $Bdf.Fbb[0]; $fh = $Bdf.Fbb[1]; $fx = $Bdf.Fbb[2]; $fy = $Bdf.Fbb[3]
    $cell = New-Object long[] $fh
    if ($null -eq $Code -or -not $Bdf.Glyphs.ContainsKey($Code)) { return ,$cell }
    $g = $Bdf.Glyphs[$Code]
    $top = $fh + $fy - ($g.Yoff + $g.H)
    $left = $g.Xoff - $fx
    $shift = $fw - $left - $g.W
    for ($y = 0; $y -lt $g.H; $y++) {
        $cy = $top + $y
        if ($cy -lt 0 -or $cy -ge $fh) { continue }
        if ($shift -ge 0) { $cell[$cy] = $cell[$cy] -bor ($g.Rows[$y] -shl $shift) }
        else { $cell[$cy] = $cell[$cy] -bor ($g.Rows[$y] -shr (-$shift)) }
    }
    ,$cell
}

$script:RowCache = @{}
function Expand-Row([long]$Row, [int]$Sw, [int]$Dw) {
    $key = "$Row/$Sw/$Dw"
    if ($script:RowCache.ContainsKey($key)) { return $script:RowCache[$key] }
    [long]$dst = 0
    for ($x = 0; $x -lt $Dw; $x++) {
        $sx = [Math]::Min($Sw - 1, [int][Math]::Floor($x * $Sw / $Dw))
        $bit = ($Row -shr ($Sw - 1 - $sx)) -band 1
        $dst = $dst -bor ($bit -shl ($Dw - 1 - $x))
    }
    $script:RowCache[$key] = $dst
    $dst
}

function Scale-Cell([long[]]$Cell, [int]$Sw, [int]$Sh, [int]$Dw, [int]$Dh) {
    $out = New-Object long[] $Dh
    for ($y = 0; $y -lt $Dh; $y++) {
        $sy = [Math]::Min($Sh - 1, [int][Math]::Floor($y * $Sh / $Dh))
        $out[$y] = Expand-Row $Cell[$sy] $Sw $Dw
    }
    ,$out
}

function Pack-Cell([long[]]$Cell, [int]$W, [int]$H) {
    $perRow = [int][Math]::Ceiling($W / 8)
    $bytes = New-Object byte[] ($perRow * $H)
    $shift = $perRow * 8 - $W
    for ($y = 0; $y -lt $H; $y++) {
        $val = $Cell[$y] -shl $shift
        for ($b = 0; $b -lt $perRow; $b++) {
            $bytes[$y * $perRow + $b] = [byte](($val -shr (($perRow - 1 - $b) * 8)) -band 0xFF)
        }
    }
    ,$bytes
}

$script:Buf = New-Object byte[] $CGROM_SIZE
function Write-Kanji([long]$Base, $Bdf, [int]$Cw, [int]$Ch, [int]$Sw, [int]$Sh) {
    $perChar = [int][Math]::Ceiling($Cw / 8) * $Ch
    $idx = 0
    $kuList = @(1..8) + @(16..84)
    foreach ($ku in $kuList) {
        for ($ten = 1; $ten -le 94; $ten++) {
            $code = (($ku + 0x20) -shl 8) -bor ($ten + 0x20)
            $cell = Get-Cell $Bdf $code
            if ($Sw -ne $Cw -or $Sh -ne $Ch) { $cell = Scale-Cell $cell $Sw $Sh $Cw $Ch }
            $packed = Pack-Cell $cell $Cw $Ch
            [Array]::Copy($packed, 0, $script:Buf, $Base + $idx * $perChar, $perChar)
            $idx++
        }
    }
}
function Write-Ank([long]$Base, $Bdf, [int]$Cw, [int]$Ch, [int]$Sw, [int]$Sh) {
    $perChar = [int][Math]::Ceiling($Cw / 8) * $Ch
    for ($code = 0; $code -le 0xFF; $code++) {
        $cell = Get-Cell $Bdf $code
        if ($Sw -ne $Cw -or $Sh -ne $Ch) { $cell = Scale-Cell $cell $Sw $Sh $Cw $Ch }
        $packed = Pack-Cell $cell $Cw $Ch
        [Array]::Copy($packed, 0, $script:Buf, $Base + $code * $perChar, $perChar)
    }
}

$fonts = Ensure-Fonts
$knj  = Parse-Bdf (Join-Path $fonts "shnmk16.bdf")
$ank  = Parse-Bdf (Join-Path $fonts "shnm8x16r.bdf")
$ank6 = Parse-Bdf (Join-Path $fonts "shnm6x12r.bdf")

Write-Kanji 0x00000 $knj 16 16 16 16
Write-Ank   0x3A000 $ank 8 8 8 16
Write-Ank   0x3A800 $ank 8 16 8 16
Write-Ank   0x3B800 $ank6 12 12 6 12
Write-Ank   0x3D000 $ank 12 24 8 16
Write-Kanji 0x40000 $knj 24 24 16 16

$outDir = Split-Path -Parent $Out
if ($outDir) { New-Item -ItemType Directory -Force $outDir | Out-Null }
[IO.File]::WriteAllBytes($Out, $script:Buf)
Write-Host "generated substitute CGROM (Shinonome): $Out $($script:Buf.Length) bytes"
Write-Host "note: glyph shapes differ from the real CG ROM; replace the file"
Write-Host "with your own dump at any time to use the original font."

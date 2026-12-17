# Build the bootable Human68k SCSI HDD image (HD00_1024_CDDA.HDS) for pix68k-cdda-starter.
#
# The image is a 40 MB SCSI disk image (HDS) in the X68SCSI1 format that
# the X68030 built-in SCSI IPL expects:
#
#     0x00000  header ('X68SCSI1', sector size / total sectors)
#     0x00400  SCSI IPL (menu program, from Human68k FORMAT.X)
#     0x00800  partition table ('X68K' + one 'Human68k' partition)
#     0x00C00  SCSI device driver (SCHDISK, from FORMAT.X)
#     0x08000  partition: partition IPL (BPB) + FAT16 x2 + root dir + data
#              sector size 1024 bytes, cluster = 1 sector, root = 512 entries
#
# The three embedded programs are extracted from FORMAT.X (in the
# Human68k 3.02 staging tree, bin/format.x), exactly as pix68k's own
# tests/x68k/make_scsi_hds.py does for its test images.
#
# CDSTOP.X (the CD-DA stop check program, source in ..\cdstop\) is taken
# from this repository and placed in the root of the image.
#
# Usage:
#     powershell -File make_hdd.ps1 -Staging DIR -Out FILE
param([Parameter(Mandatory=$true)][string]$Staging,
      [Parameter(Mandatory=$true)][string]$Out)
$ErrorActionPreference = "Stop"

$SECTOR = 1024
$ROOT_ENTRIES = 512
$ENTRY_BYTES = 32
$FAT_COPIES = 2
$MEDIA = 0xF8
$SIZE_KB = 40 * 1024
$PSTART_KB = 0x20
$PART_SECTORS = $SIZE_KB - $PSTART_KB
$FAT_DATE = ((2026 - 1980) -shl 9) -bor (12 -shl 5) -bor 9
$FAT_TIME = (12 -shl 11)

$CONFIG_SYS = (@(
    "FILES     = 30", "BUFFERS   = 20 1024", "LASTDRIVE = Z:",
    "PROCESS   = 32 10 100", "KEY       = \KEY.SYS",
    "USKCG     = \USKCG.SYS", "BELL      = \BEEP.SYS",
    "DEVICE    = \SYS\PRNDRV.SYS", "DEVICE    = \SYS\RSDRV.SYS",
    "DEVICE    = \SYS\FLOAT2.X", "DEVICE    = \SYS\FDDEVICE.X",
    "DEVICE    = \SYS\HISTORY.X /D\HIS\ /SH2,8,4",
    "DEVICE    = \CDDRV.SYS /I6 /B64",
    "ENVSET    = 512 \STARTUP.ENV", "EXCONFIG  = \SYS\CONFIGED.X"
) -join "`r`n") + "`r`n" + [char]0x1A
$AUTOEXEC_BAT = (@(
    "ECHO OFF", "PATH A:\;A:\SYS;A:\BIN;A:\BASIC2;A:\ETC;",
    "ECHO  pix68k-cdda-starter",
    "ECHO  CD-DA test disc is on SCSI ID 6 (drive letter assigned by CDDRV).",
    "ECHO  Type  CDC  to start the CD player.",
    "ECHO  Type  CDSTOP  to check that CD-DA stop works."
) -join "`r`n") + "`r`n"
$ENC = [System.Text.Encoding]::ASCII
$script:CdstopPath = Join-Path $PSScriptRoot "..\cdstop\CDSTOP.X"

function U16BE([int]$v) { ,[byte[]]@( (($v -shr 8) -band 0xFF), ($v -band 0xFF) ) }
function U32BE([long]$v) {
    ,[byte[]]@( (($v -shr 24) -band 0xFF), (($v -shr 16) -band 0xFF),
               (($v -shr 8) -band 0xFF), ($v -band 0xFF) )
}
function U16LE([int]$v) { ,[byte[]]@( ($v -band 0xFF), (($v -shr 8) -band 0xFF) ) }
function U32LE([long]$v) {
    ,[byte[]]@( ($v -band 0xFF), (($v -shr 8) -band 0xFF),
               (($v -shr 16) -band 0xFF), (($v -shr 24) -band 0xFF) )
}
function SetAt([byte[]]$Img, [long]$Off, [byte[]]$Data) {
    [Array]::Copy($Data, 0, $Img, $Off, $Data.Length)
}
function CatBytes([byte[]]$a, [byte[]]$b) {
    $r = New-Object byte[] ($a.Length + $b.Length)
    [Array]::Copy($a, 0, $r, 0, $a.Length)
    [Array]::Copy($b, 0, $r, $a.Length, $b.Length)
    ,$r
}
function IndexOfBytes([byte[]]$Hay, [byte[]]$Needle, [int]$Start) {
    for ($i = $Start; $i -le $Hay.Length - $Needle.Length; $i++) {
        $ok = $true
        for ($j = 0; $j -lt $Needle.Length; $j++) {
            if ($Hay[$i + $j] -ne $Needle[$j]) { $ok = $false; break }
        }
        if ($ok) { return $i }
    }
    return -1
}
function Fat16-Layout([int]$Sectors) {
    $rootSectors = $ROOT_ENTRIES * $ENTRY_BYTES / $SECTOR
    $afterRoot = $Sectors - 1 - $rootSectors
    $values = $afterRoot - $FAT_COPIES + 2
    $fat = [Math]::Max(1, [int][Math]::Ceiling($values * 2 / $SECTOR))
    @($fat, ($afterRoot - $FAT_COPIES * $fat))
}

# --- Fat16Writer state ---
$script:Img = $null
$script:FatAt = 0; $script:FatBytes = 0; $script:RootAt = 0; $script:DataAt = 0
$script:Fat = $null; $script:Unused = 2

function Writer-Init([long]$PartOff, [int]$Sectors, [int]$FatSectors, [int]$Clusters) {
    $script:FatAt = $PartOff + $SECTOR
    $script:FatBytes = $FatSectors * $SECTOR
    $script:RootAt = $script:FatAt + $FAT_COPIES * $script:FatBytes
    $script:DataAt = $script:RootAt + $ROOT_ENTRIES * $ENTRY_BYTES
    if ($script:DataAt + $Clusters * $SECTOR -gt $PartOff + $Sectors * $SECTOR) {
        throw "FAT and clusters do not fit in partition"
    }
    $script:Fat = New-Object int[] ($Clusters + 2)
    $script:Fat[0] = ($MEDIA -shl 8) -bor 0xFF
    $script:Fat[1] = 0xFFFF
    $script:Unused = 2
}
function W-Take([int]$Count) {
    $head = $script:Unused
    if ($head + $Count -gt $script:Fat.Length) { throw "out of clusters" }
    for ($c = $head; $c -lt $head + $Count - 1; $c++) { $script:Fat[$c] = $c + 1 }
    $script:Fat[$head + $Count - 1] = 0xFFFF
    $script:Unused = $head + $Count
    $head
}
function W-Put([int]$First, [byte[]]$Content) {
    if ($Content.Length -gt 0) {
        SetAt $script:Img ($script:DataAt + ($First - 2) * $SECTOR) $Content
    }
}
function Write-Dir($Tree, [int]$Cluster, [bool]$RootFlag) {
    $table = New-Object System.Collections.Generic.List[byte]
    $here = 0
    if ($RootFlag) {
        if ($Tree.Count -gt $ROOT_ENTRIES) { throw "too many root entries" }
    } else {
        $here = W-Take ([int][Math]::Ceiling(($Tree.Count + 2) * $ENTRY_BYTES / $SECTOR))
        foreach ($dots in @(@(".", $here), @("..", $Cluster))) {
            $e = New-Object byte[] 32
            $nb = $ENC.GetBytes($dots[0].PadRight(11))
            [Array]::Copy($nb, 0, $e, 0, 11)
            $e[11] = 0x10
            [Array]::Copy((U16LE $dots[1]), 0, $e, 26, 2)
            $table.AddRange($e)
        }
    }
    foreach ($node in $Tree) {
        $entry = $node.E; $content = $node.C
        $first = 0; $size = 0
        if ($content -is [System.Collections.ArrayList]) {
            $first = Write-Dir $content $here $false
        } else {
            $size = $content.Length
            if ($size -gt 0) {
                $first = W-Take ([int][Math]::Ceiling($size / $SECTOR))
                W-Put $first $content
            }
        }
        $tail = CatBytes (U16LE $first) (U32LE $size)
        [Array]::Copy($tail, 0, $entry, 26, 6)
        $table.AddRange($entry)
    }
    $bytes = $table.ToArray()
    if ($RootFlag) { SetAt $script:Img $script:RootAt $bytes }
    else { W-Put $here $bytes }
    $here
}
function Writer-Finish {
    $packed = New-Object byte[] ($script:Fat.Length * 2)
    for ($i = 0; $i -lt $script:Fat.Length; $i++) {
        $b = U16BE $script:Fat[$i]
        $packed[$i * 2] = $b[0]; $packed[$i * 2 + 1] = $b[1]
    }
    for ($c = 0; $c -lt $FAT_COPIES; $c++) {
        SetAt $script:Img ($script:FatAt + $c * $script:FatBytes) $packed
    }
}

function Make-Entry([string]$Name, [int]$Attr = 0x20) {
    $dot = $Name.LastIndexOf(".")
    if ($dot -ge 0) { $base = $Name.Substring(0, $dot); $ext = $Name.Substring($dot + 1) }
    else { $base = $Name; $ext = "" }
    if ($base.Length -lt 1 -or $base.Length -gt 18 -or $ext.Length -gt 3 -or
        $base -notmatch '^[A-Za-z0-9_+\-]+$' -or $ext -notmatch '^[A-Za-z0-9_+\-]*$') {
        throw "bad name: $Name"
    }
    $e = New-Object byte[] 32
    $b8 = $base.Substring(0, [Math]::Min(8, $base.Length)).PadRight(8)
    [Array]::Copy($ENC.GetBytes($b8), 0, $e, 0, 8)
    [Array]::Copy($ENC.GetBytes($ext.PadRight(3)), 0, $e, 8, 3)
    $e[11] = $Attr
    if ($base.Length -gt 8) {
        $over = $ENC.GetBytes($base.Substring(8))
        [Array]::Copy($over, 0, $e, 12, $over.Length)
    }
    [Array]::Copy((U16LE $FAT_TIME), 0, $e, 22, 2)
    [Array]::Copy((U16LE $FAT_DATE), 0, $e, 24, 2)
    ,$e
}

$script:Want = @{}
function File-Node([string]$Name, [byte[]]$Data, [string]$Key) {
    $script:Want[$Key] = $Data
    @{ E = (Make-Entry $Name); C = $Data }
}
function Dir-Node([string]$HostDir, [string]$Prefix) {
    $names = [string[]]@(Get-ChildItem $HostDir | ForEach-Object { $_.Name })
    [Array]::Sort($names, [StringComparer]::Ordinal)
    $nodes = New-Object System.Collections.ArrayList
    foreach ($name in $names) {
        $path = Join-Path $HostDir $name
        $uname = $name.ToUpper()
        if ((Get-Item $path) -is [IO.DirectoryInfo]) {
            $sub = Dir-Node $path "$Prefix$uname/"
            [void]$nodes.Add(@{ E = (Make-Entry $uname 0x10); C = $sub })
        } else {
            [void]$nodes.Add((File-Node $uname ([IO.File]::ReadAllBytes($path)) "$Prefix$uname"))
        }
    }
    ,$nodes
}

function Extract-ScsiParts([byte[]]$FormatX) {
    $body = New-Object byte[] ($FormatX.Length - 0x40)
    [Array]::Copy($FormatX, 0x40, $body, 0, $body.Length)
    $marker = $ENC.GetBytes("X68000 SCSI DISK IPL MENU")
    $iplAt = IndexOfBytes $body $marker 0
    $ipl = -1; $pos = 0
    $seq = [byte[]]@(0x60, 0x00, 0x00, 0xCA)
    while ($true) {
        $hit = IndexOfBytes $body $seq $pos
        if ($hit -lt 0 -or $hit -ge $iplAt) { break }
        $ipl = $hit; $pos = $hit + 1
    }
    $drvSeq = [byte[]]@(0xFF, 0xFF, 0xFF, 0xFF, 0x40, 0x00)
    $drv = IndexOfBytes $body $drvSeq 0
    $schdisk = CatBytes ([byte[]]@(0x01)) ($ENC.GetBytes("SCHDISK"))
    while ($drv -ge 0) {
        $ok = $true
        for ($j = 0; $j -lt 8; $j++) { if ($body[$drv + 14 + $j] -ne $schdisk[$j]) { $ok = $false; break } }
        if ($ok) { break }
        $drv = IndexOfBytes $body $drvSeq ($drv + 1)
    }
    $partMarker = CatBytes ([byte[]]@(0x60, 0x24)) ($ENC.GetBytes("SHARP/KG"))
    $partAt = IndexOfBytes $body $partMarker 0
    if ($iplAt -lt 0 -or $ipl -le 0 -or $drv -le 0 -or $partAt -lt 0) {
        throw "SCSI IPL / driver not found in FORMAT.X"
    }
    $scsiIpl = New-Object byte[] 1000
    [Array]::Copy($body, $ipl, $scsiIpl, 0, 1000)
    $driver = New-Object byte[] 0x3358
    [Array]::Copy($body, $drv, $driver, 0, 0x3358)
    $partIpl = New-Object byte[] 0x400
    [Array]::Copy($body, $partAt, $partIpl, 0, 0x2C6)
    @{ Ipl = $scsiIpl; Driver = $driver; Part = $partIpl }
}

function Build-Tree {
    $human = Join-Path $Staging "human"
    $root = New-Object System.Collections.ArrayList
    [void]$root.Add((File-Node "HUMAN.SYS" ([IO.File]::ReadAllBytes((Join-Path $human "human.sys"))) "HUMAN.SYS"))
    [void]$root.Add(@{ E = (Make-Entry "Human68k" 0x08); C = [byte[]]@() })
    [void]$root.Add((File-Node "CONFIG.SYS" ($ENC.GetBytes($CONFIG_SYS)) "CONFIG.SYS"))
    [void]$root.Add((File-Node "AUTOEXEC.BAT" ($ENC.GetBytes($AUTOEXEC_BAT)) "AUTOEXEC.BAT"))
    foreach ($fn in "key.sys", "uskcg.sys", "beep.sys", "startup.env", "command.x") {
        $u = $fn.ToUpper()
        [void]$root.Add((File-Node $u ([IO.File]::ReadAllBytes((Join-Path $human $fn))) $u))
    }
    [void]$root.Add((File-Node "CDDRV.SYS" ([IO.File]::ReadAllBytes((Join-Path $Staging "cddrv.sys"))) "CDDRV.SYS"))
    [void]$root.Add((File-Node "CDC.X" ([IO.File]::ReadAllBytes((Join-Path $Staging "cdc.x"))) "CDC.X"))
    [void]$root.Add((File-Node "CDCLUN.X" ([IO.File]::ReadAllBytes((Join-Path $Staging "cdclun.x"))) "CDCLUN.X"))
    [void]$root.Add((File-Node "CDSTOP.X" ([IO.File]::ReadAllBytes($script:CdstopPath)) "CDSTOP.X"))
    foreach ($f in Get-ChildItem $human -File) {
        if ($f.Name -match '\.txt$' -and $f.Name -match '[^\x20-\x7E]') {
            [void]$root.Add((File-Node "LICENSE.TXT" ([IO.File]::ReadAllBytes($f.FullName)) "LICENSE.TXT"))
        }
    }
    foreach ($d in "sys", "bin", "ask", "his", "etc", "basic2") {
        $u = $d.ToUpper()
        $sub = Dir-Node (Join-Path $human $d) "$u/"
        [void]$root.Add(@{ E = (Make-Entry $u 0x10); C = $sub })
    }
    # expected contents for verification
    $humanFull = [IO.Path]::GetFullPath($human)
    Get-ChildItem $human -Recurse -File | ForEach-Object {
        $rel = $_.FullName.Substring($humanFull.Length + 1).Replace("\", "/").ToUpper()
        if ($rel -eq "CONFIG.SYS" -or $rel -eq "AUTOEXEC.BAT") { return }
        if ($rel -match '[^\x20-\x7E]') { return }
        if (-not $script:Want.ContainsKey($rel)) {
            $script:Want[$rel] = [IO.File]::ReadAllBytes($_.FullName)
        }
    }
    ,$root
}

$script:VGot = $null
function Verify-Image([byte[]]$Img) {
    $layout = Fat16-Layout $PART_SECTORS
    $fatSectors = $layout[0]
    $part = $PSTART_KB * 1024
    $fatAt = $part + $SECTOR
    $rootAt = $fatAt + $FAT_COPIES * $fatSectors * $SECTOR
    $dataAt = $rootAt + $ROOT_ENTRIES * $ENTRY_BYTES
    $script:VGot = @{}
    $rootBytes = New-Object byte[] ($ROOT_ENTRIES * $ENTRY_BYTES)
    [Array]::Copy($Img, $rootAt, $rootBytes, 0, $rootBytes.Length)
    $stack = New-Object System.Collections.Stack
    $stack.Push(@($rootBytes, ""))
    while ($stack.Count -gt 0) {
        $item = $stack.Pop()
        [byte[]]$Bytes = $item[0]; [string]$Prefix = $item[1]
        for ($i = 0; $i + 32 -le $Bytes.Length; $i += 32) {
            $e = New-Object byte[] 32
            [Array]::Copy($Bytes, $i, $e, 0, 32)
            if ($e[0] -eq 0) { break }
            if ($e[0] -eq 0xE5) { continue }
            $base = $ENC.GetString([byte[]]$e[0..7]).TrimEnd()
            $ext = $ENC.GetString([byte[]]$e[8..10]).TrimEnd()
            $over = $ENC.GetString([byte[]]$e[12..21])
            $nul = $over.IndexOf([char]0)
            if ($nul -ge 0) { $over = $over.Substring(0, $nul) }
            $over = $over.TrimEnd()
            $nm = $base + $over + $(if ($ext) { ".$ext" } else { "" })
            if ($nm -eq "." -or $nm -eq "..") { continue }
            $cl = [int]$e[26] -bor ([int]$e[27] -shl 8)
            $sz = [int]$e[28] -bor ([int]$e[29] -shl 8) -bor ([int]$e[30] -shl 16) -bor ([int]$e[31] -shl 24)
            $attr = $e[11]
            if ($attr -band 0x08) { continue }
            $ms = New-Object IO.MemoryStream
            $c = $cl
            while ($c -ge 2 -and $c -lt 0xFFF8) {
                $ms.Write($Img, $dataAt + ($c - 2) * $SECTOR, $SECTOR)
                $c = ([int]$Img[$fatAt + $c * 2] -shl 8) -bor [int]$Img[$fatAt + $c * 2 + 1]
            }
            [byte[]]$data = $ms.ToArray()
            if ($attr -band 0x10) {
                $stack.Push(@($data, "$Prefix$nm/"))
            } else {
                if ($sz -eq 0) { $data = [byte[]]@() }
                elseif ($sz -lt $data.Length) { $data = [byte[]]$data[0..($sz - 1)] }
                $script:VGot["$Prefix$nm"] = $data
            }
        }
    }
    $bad = @()
    foreach ($k in $script:Want.Keys) {
        if (-not $script:VGot.ContainsKey($k)) { $bad += $k; continue }
        $a = $script:Want[$k]; $b = $script:VGot[$k]
        if ($a.Length -ne $b.Length) { $bad += $k; continue }
        for ($i = 0; $i -lt $a.Length; $i++) { if ($a[$i] -ne $b[$i]) { $bad += $k; break } }
    }
    @{ Got = $script:VGot; Bad = $bad }
}

# --- main ---
foreach ($p in @("human", "cddrv.sys", "cdc.x", "cdclun.x", "human\bin\format.x")) {
    if (-not (Test-Path (Join-Path $Staging $p))) { throw "missing staging input: $p" }
}
if (-not (Test-Path $script:CdstopPath)) { throw "missing CDSTOP.X: $script:CdstopPath" }
$parts = Extract-ScsiParts ([IO.File]::ReadAllBytes((Join-Path $Staging "human\bin\format.x")))
$scsiIpl = $parts.Ipl; $driver = $parts.Driver; $partIpl = $parts.Part
$tree = Build-Tree

$script:Img = New-Object byte[] ($SIZE_KB * 1024)
$hdr = New-Object byte[] 0x400
[Array]::Copy($ENC.GetBytes("X68SCSI1"), 0, $hdr, 0, 8)
SetAt $hdr 8 (CatBytes (U16BE 512) (U32BE ($SIZE_KB * 2)))
$hdr[14] = 1
$label = $ENC.GetBytes("Human68K SCSI-DISK by Keisoku Giken")
[Array]::Copy($label, 0, $hdr, 16, $label.Length)
SetAt $script:Img 0 $hdr
SetAt $script:Img 0x400 $scsiIpl
$pt = New-Object byte[] 0x400
[Array]::Copy($ENC.GetBytes("X68K"), 0, $pt, 0, 4)
SetAt $pt 4 (CatBytes (CatBytes (U32BE $SIZE_KB) (U32BE $SIZE_KB)) (U32BE $SIZE_KB))
[Array]::Copy($ENC.GetBytes("Human68k"), 0, $pt, 0x10, 8)
SetAt $pt 0x18 (CatBytes (U32BE $PSTART_KB) (U32BE $PART_SECTORS))
SetAt $script:Img 0x800 $pt
SetAt $script:Img 0xC00 $driver

$part = $PSTART_KB * 1024
$layout = Fat16-Layout $PART_SECTORS
$fatSectors = $layout[0]; $clusters = $layout[1]
$bpb = @()
$bpb += U16BE $SECTOR; $bpb += [byte[]]@(1); $bpb += [byte[]]@(2)
$bpb += U16BE 1; $bpb += U16BE $ROOT_ENTRIES; $bpb += U16BE 0
$bpb += [byte[]]@(0xF7); $bpb += [byte[]]@($fatSectors)
$bpb += U32BE $PART_SECTORS; $bpb += U32BE $PSTART_KB
$flat = New-Object System.Collections.Generic.List[byte]
foreach ($chunk in $bpb) { $flat.AddRange([byte[]]$chunk) }
SetAt $partIpl 0x12 $flat.ToArray()
SetAt $script:Img $part $partIpl

Writer-Init $part $PART_SECTORS $fatSectors $clusters
$script:Fat[0] = 0xF7FF
$script:Fat[1] = 0xFF00
[void](Write-Dir $tree 0 $true)
Writer-Finish

[IO.File]::WriteAllBytes($Out, $script:Img)
$result = Verify-Image $script:Img
$got = $result.Got; $bad = $result.Bad
Write-Host "files in image: $($got.Count) / expected: $($script:Want.Count)"
Write-Host "mismatches: $(if ($bad.Count) { $bad -join ', ' } else { 'none' })"
$sha = [System.Security.Cryptography.SHA256]::Create()
try { $hashBytes = $sha.ComputeHash([IO.File]::ReadAllBytes($Out)) } finally { $sha.Dispose() }
$hash = -join ($hashBytes[0..7] | ForEach-Object { $_.ToString("x2") })
Write-Host "image: $Out $($script:Img.Length) bytes, sha256 $hash"
if ($bad.Count) { throw "verification failed" }

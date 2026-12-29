# Trying CD-DA on pix68k

[日本語](guide.md)

How to play CD-DA (CD audio tracks) on the pix68k X68000 emulator. The included test CD data (copyright-free, fully synthesized) lets you verify the whole path, from driver installation to playback.

## Overview

1. Get a pix68k binary
2. Prepare CGROM.DAT (a substitute font ROM is generated automatically if you don't have one; a dump from your own machine is used when present)
3. Run the start script (it downloads the required software, builds a bootable HDD image, and launches pix68k)
4. Once Human68k is up, play the test CD with CDC

## 1. pix68k binary

Build pix68k with the bundled build script: `00-build_pix68k.bat` on Windows, or `00-build_pix68k.sh` on macOS / Ubuntu. It installs the dependencies, builds, and places the binary in `work/bin/` (where the start scripts look for it). The Windows build does not need Visual Studio; it uses MSYS2's GCC (MinGW-w64), and the script tries to install MSYS2 via winget if it is missing. Note that MSYS2's SDL2 package is now provided by the sdl2-compat layer, which also needs SDL3.dll at runtime; SDL3.dll in turn depends on libiconv-2.dll, and without it startup fails with "Failed loading SDL3 library." The build script places all three — SDL2.dll, SDL3.dll and libiconv-2.dll — in `work/bin/`, so copy all three if you do it manually. To build manually, follow the workflow files (`.github/workflows/build-pix68k-*.yml`), which contain the same steps. Expect a few minutes of compiling, or roughly 10-20 minutes on a first run including dependency and MSYS2 installation.

To remove the build environment again, run `99-remove_build_env.bat` on Windows or `99-remove_build_env.sh` on macOS / Ubuntu. It deletes the build artifacts (`work/src` and `work/bin`) and, on Windows, also uninstalls MSYS2 itself, asking for confirmation at each step. On macOS / Ubuntu the installed dependency packages (SDL2 and friends) are general-purpose tools and are left in place; the script's comments show the commands to remove them too if wanted.

Note that upstream pix68k does not distribute prebuilt binaries of the host version (the SDL build for macOS / Linux / Windows); its Releases contain only the bare-metal Raspberry Pi zip and the pix68kcli command-line tool. For Windows in particular, the upstream documentation (docs/build-and-test.md) states that the Windows build is for people building it themselves, is not included in releases, and is not guaranteed to work. This repository likewise does not redistribute built binaries via Releases or otherwise, so please do not redistribute a binary you obtained.

To build it yourself or use another distribution:

- Upstream pix68k (macOS / Ubuntu): https://github.com/j3tm0t0/pix68k
- x68k-xvi's fork (distributes Windows builds): https://github.com/x68k-xvi/pix68k

## 2. CGROM.DAT

The X68000 CG ROM (font ROM) is not freely distributed, so the real `CGROM.DAT` cannot be downloaded. Instead, when `work/rom/CGROM.DAT` is missing at setup time, the script downloads the Shinonome font family (public domain, distributed by the efont project) and generates a substitute font ROM with the same layout as the real one. Nothing is bundled in this kit: both the fonts and the generated ROM are produced on your machine at setup time.

- Shinonome font source: http://openlab.ring.gr.jp/efont/dist/shinonome/ (public domain)
- On Windows 10 the bundled tar cannot unpack bzip2 archives, so the Windows generator script automatically falls back to Ubuntu's source archive (gzip format, with byte-identical font files) when extraction fails
- The substitute's glyph shapes differ from the real hardware font. If you have a `CGROM.DAT` (768 KB) dumped from your own machine, place it in `work/rom/`; it takes priority and is never overwritten.

The IPL ROM is part of Sharp's free release: the start script automatically fetches the X68030 `IPLROM30.DAT`. Source and license terms:

- X68000 LIBRARY "IPL-ROM": http://retropc.net/x68000/software/sharp/x68bios/
- License terms: http://retropc.net/x68000/software/sharp/license.htm

## 3. Start script

Nothing extra to install in principle. Windows uses only PowerShell, curl and tar (all built into Windows 10/11); macOS and Ubuntu use the bundled Python 3. For LZH extraction, the tar bundled with Windows works as-is, but the tar (bsdtar) bundled with macOS cannot extract this kit's LZH archives, so macOS needs `lhasa` (`brew install lhasa`; running `00-build_pix68k.sh` first installs it for you). On Ubuntu, install `lhasa` too if no extractor is present (`sudo apt install lhasa`).

- Windows: run `01-start.bat`
- macOS / Ubuntu: run `./01-start.sh`

The script does the following automatically (safe to re-run; downloads are cached):

1. Downloads the required software from its official sources
   - Human68k 3.02 (X68000 LIBRARY): http://retropc.net/x68000/software/sharp/human302/
   - IPLROM30.DAT (X68000 LIBRARY)
   - CDDRV.SYS 0.09 (Vector): https://www.vector.co.jp/soft/dl/x68/hardware/se021968.html
   - CDC 1.10 / CDCLUN (TNB Seisakusho): https://tnb製作所.com/
2. Builds the bootable HDD image `work/HD00_1024_CDDA.HDS` (40 MB): a full Human68k 3.02 installation plus the CDDRV.SYS CD-ROM driver (configured for SCSI ID 6), the CDC CD player, and the CDSTOP stop-check program
3. Generates `work/pix68k.cfg` (X68030, 4 MB RAM, HDD at SCSI ID 0, CD at SCSI ID 6) and starts pix68k with `--config`. Settings saved from pix68k's menu are written back to this file
4. Launches pix68k

If CGROM.DAT is missing, a substitute font ROM is generated automatically (see 2 above). The script stops with an explanation only if that generation also fails.

## 4. After boot

At the Human68k command prompt:

### Play CD-DA

Use the CDC CD player. CDC targets SCSI ID 6 by default, which matches this kit.

```
CDC /L
```

lists the tracks and playing times.

```
CDC ALL
```

plays all tracks. The test CD contains a 1 kHz tone, a 500 Hz tone, a left/right check, an arpeggio, and a frequency sweep (see `cdda/TRACKS.txt`). Plain `CDC` shows the current status; `CDC 3` starts playing at track 3.

Audio is mixed directly into pix68k's sound output (the same idea as a real CD-ROM drive producing its own audio on real hardware).

### Checking that CD-DA stop works

The bundled CDSTOP program checks whether playback actually stops. It is in the root of the HDD image, so just type:

```
CDSTOP
```

The test CD plays for a few seconds, a stop request is issued automatically, and the result is shown on screen:

- `RESULT: STOPPED` — stop works (the sound cuts off at the stop request)
- `RESULT: STILL PLAYING` — stop does not work (playback continues even though the stop request reported success)

CDSTOP is a small program written for this kit that plays and stops through the CD control call, the driver interface (CDDEV.SYS / CDDRV.SYS) that CD player software uses. The source is in `cdstop/cdstop.c`. If your CD drive is not D:, pass the letter, e.g. `CDSTOP E:`.

This is the same path as the stop button of SXCDP, a CD player for SX-Window. The driver converts the stop request into a START STOP UNIT command, and on a real drive playback ends as a side effect. Trying SXCDP itself requires an SX-Window environment, so CDSTOP extracts just that path so it can be tried from the prompt.

### Also verifying data reading (optional)

The kit also includes a mixed-mode disc, `cdda/CD60_TEST_MIXED.CUE` (a data track plus 5 audio tracks), if you want to verify CD-ROM data reading as well. Point the `cd=` line in `work/pix68k.cfg` at that CUE sheet and restart. On the drive assigned by the CDDRV.SYS driver (drive D in this kit's configuration; the driver's boot message also shows `(D:)`):

```
D:
DIR
```

If `README.TXT` is listed, data reading works. Type `A:` to return to the HDD. Note that on the mixed disc track 1 is the data track, so audio playback starts at track 2 (use `CDC 2` or `CDC ALL`).

## 5. Use your own CD

Edit the `cd=` line in `work/pix68k.cfg` to point at your own CD image's CUE sheet (paths are resolved relative to the folder containing the config file). Supported forms:

- Music CDs: a single WAV file + CUE sheet (an Exact Audio Copy "copy image and create CUE sheet, uncompressed" rip is the reliable form)
- Game CDs etc.: a BIN (IMG) file + a CUE / CCD / CDM sheet with the same base name

The WAV must be 44.1 kHz / 16-bit / stereo PCM. A lone ISO file cannot play audio tracks.

## 6. Troubleshooting

- **No text on screen**: CGROM.DAT is missing (substitute generation failed) or in the wrong place (`work/rom/CGROM.DAT`)
- **Does not boot**: check that `work/rom/IPLROM30.DAT` exists (it is normally fetched automatically)
- **CD drive not visible**: check that CONFIG.SYS loads CDDRV.SYS and that the CD is at SCSI ID 6 (`cd_id=6`)
- **DIR works but no sound**: the driver must support the CD-DA playback commands. This kit's CDDRV.SYS does, but its documentation notes CD-DA works correctly only on SCSI-2 machines (the X68030 configuration in this kit qualifies). If `CDC /L` lists tracks but playback is silent, also check pix68k's volume and mixer (Shift+F12)

## 7. About the bundled software

- **CDDRV.SYS** (Jun Yamazaki, free software): a CDDEV.SYS-compatible CD-ROM driver with CD-DA playback support
- **CDDEV.SYS** (Keisoku Giken): the original CD-DA-capable driver, but a commercial product, so this kit does not fetch or bundle it. If you own it, you can use it in place of CDDRV.SYS
- **CDC / CDCLUN** (TNB Seisakusho, free software): a CD player and a helper for multi-disc changers. CDCLUN is not needed for a single drive
- **CDSTOP** (written for this kit): a small program that checks whether CD-DA stop works. The executable and source (`cdstop/`) are included, and it is placed in the root of the HDD image
- **Human68k 3.02**: fetched from the free release authorized by Sharp and the other rights holders. Redistribution follows the license terms (also stored as LICENSE.TXT inside the HDD image)

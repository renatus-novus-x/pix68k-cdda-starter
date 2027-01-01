# pix68k-cdda-starter

[![pix68k (macOS)](https://github.com/renatus-novus-x/pix68k-cdda-starter/actions/workflows/build-pix68k-macos.yml/badge.svg?branch=main)](https://github.com/renatus-novus-x/pix68k-cdda-starter/actions/workflows/build-pix68k-macos.yml) [![pix68k (Ubuntu)](https://github.com/renatus-novus-x/pix68k-cdda-starter/actions/workflows/build-pix68k-ubuntu.yml/badge.svg?branch=main)](https://github.com/renatus-novus-x/pix68k-cdda-starter/actions/workflows/build-pix68k-ubuntu.yml) [![pix68k (Windows)](https://github.com/renatus-novus-x/pix68k-cdda-starter/actions/workflows/build-pix68k-windows.yml/badge.svg?branch=main)](https://github.com/renatus-novus-x/pix68k-cdda-starter/actions/workflows/build-pix68k-windows.yml)

[English](README.en.md) | [日本語](README.md)

A starter kit for playing CD audio tracks (CD-DA) on the pix68k X68000 emulator. Run two scripts and a Human68k environment with a CD-ROM driver installed is built automatically, ready to play the included copyright-free test disc (5 audio tracks) in a CD player. Fetching Human68k and the driver, and generating the boot HDD image, are all handled by the scripts.

## Quick start

1. Prepare pix68k — build it by running `00-build_pix68k.bat` (Windows) or `./00-build_pix68k.sh` (macOS / Ubuntu), or place a pre-built binary in `work/bin/`
   - Windows: nothing extra to install (MSYS2, which the build needs, is installed automatically; Visual Studio is not required)
   - macOS: Homebrew is required (the dependencies and lhasa, for LZH extraction, are installed automatically)
   - Ubuntu: the dependencies are installed automatically with sudo
   - Expect roughly 10-20 minutes on a first run including installation, and a few minutes afterwards
2. Optionally place a CG ROM dumped from your own machine at `work/rom/CGROM.DAT`; a substitute is generated automatically otherwise
3. Run `01-start.bat` (Windows) or `./01-start.sh` (macOS / Ubuntu)

Once Human68k boots, the CD appears as drive D. `CDC /L` lists the tracks (5) and `CDC ALL` plays them all; the first track is a 1 kHz test tone.

See the [setup guide](docs/guide.en.md) for details and troubleshooting.

## Requirements

- pix68k itself (build it with the bundled build script `00-build_pix68k.bat` / `00-build_pix68k.sh`, or place a pre-built binary in `work/bin/` and use that. This repository does not redistribute built binaries via Releases or otherwise, and please do not redistribute a binary you obtained)
- An X68000 CG ROM image (not included in this repository. If you don't have one, the setup generates a substitute font ROM from the public-domain Shinonome fonts; a dump from your own machine takes priority when present. The scripts fetch the freely distributed IPL ROM)
- Human68k and the related software are fetched from their distributors by the setup scripts

## Contents

- `cdda/` — a copyright-free CD-DA test disc
  - `CD60_TEST.WAV` + `CD60_TEST.CUE`: audio-only disc (5 audio tracks); this is the start scripts' default
  - `CD60_TEST_MIXED.BIN` + `CD60_TEST_MIXED.CUE`: data track (ISO 9660) plus 5 audio tracks, for also verifying CD-ROM data reading
  - See `cdda/TRACKS.txt` for the track list (test tones, a stereo check, an original arpeggio pattern, a frequency sweep). Everything is synthesized/generated; no third-party material is included.
  - File names follow a SCSI device naming scheme (device kind, SCSI ID, sector size): `HD00_1024` = hard disk, ID 0, 1024-byte sectors; `CD60` = CD, ID 6, LUN 0
- `cdstop/` — CDSTOP, a small program written for this kit that checks whether CD-DA stop works (source included). It is placed in the root of the HDD image, so after boot you just type `CDSTOP`. It reproduces the stop path used by the stop button of SXCDP, a CD player for SX-Window, extracted so it can be tried without an SX-Window environment
- Setup guide with links to the required software — [docs/guide.en.md](docs/guide.en.md)
- Setup scripts (fetch the required software and Human68k, generate an HDD image, and boot)
  - Windows: `01-start.bat`; macOS / Ubuntu: `01-start.sh`
- pix68k build scripts (run the same steps as the workflows locally and place the binary in `work/bin/`)
  - Windows: `00-build_pix68k.bat`; macOS / Ubuntu: `00-build_pix68k.sh` (removal: `99-remove_build_env.bat` / `99-remove_build_env.sh`)
- GitHub Actions builds of pix68k (a fork for Windows; upstream for macOS / Ubuntu)

## Background

The CD-ROM emulation in pix68k implements the CD-DA playback commands (PLAY AUDIO and friends). Actually hearing audio tracks, however, requires a Human68k environment with a CD-DA-capable CD-ROM driver installed, plus a CD image that contains audio tracks — and getting there is not obvious. This repository automates that setup so you can boot the machine, start a CD player, and hear the test disc, reproducibly.

## Limitations

- Built pix68k binaries are not redistributed. Build it yourself or obtain it from its distributor
- The substitute CG ROM is generated from the Shinonome fonts, so its glyphs differ from the real machine's font. Place a CG ROM dumped from your own machine to use the original
- The Windows build of pix68k needs three DLLs at runtime (SDL2.dll, SDL3.dll, libiconv-2.dll). The build script places all three; copy all three if you do it manually (see the setup guide)
- On macOS, LZH extraction needs lhasa (the build script installs it automatically)

## Status

Verified end to end — build, boot, and CD-DA playback — on real Windows, macOS and Ubuntu machines (2026-12-10; X68030 configuration, Human68k boots, the CD is recognized as drive D, and playback through CDC is confirmed).

## About Pi68K

The boot HDD image and test disc generated by this kit also work on [Pi68K](https://beta.studio-r.tokyo/en/products/pi68k/) by STUDIO-R (verified 2026-12-29 with the Windows build, version 0.2.17). The start scripts are for pix68k, so assign the images manually in Pi68K. SCSI disks require the external SCSI board ROM (`scsiexrom.dat`, not included in this kit). Assign the generated `work/HD00_1024_CDDA.HDS` to SCSI 0 and the mixed test disc `cdda/CD60_TEST_MIXED.CUE` to SCSI 6, set BOOT to SCSI0, and Human68k boots with the CD as drive D. The data track is track 1, so the audio tracks are 2–6 (`CDC 2` plays the 1 kHz test tone).

Use the mixed test disc `CD60_TEST_MIXED.BIN` + `CD60_TEST_MIXED.CUE` with Pi68K; the audio-only `CD60_TEST.WAV` + `CD60_TEST.CUE` is the default for pix68k, not the one to use here. Note that stopping via `CDSTOP` did not take effect in 0.2.17, but this was fixed in 0.2.19, which reports `RESULT: STOPPED` (verified 2026-12-31 with the Linux build).

## About TwinX68

The boot HDD image and test disc generated by this kit also work on [TwinX68](https://github.com/I-love-rings/TwinX68) by I-love-rings (Windows; verified 2027-01-01 with version 1.1.0). The start scripts are for pix68k, so assign the images manually in TwinX68. Select the X68030 model, assign the generated `work/HD00_1024_CDDA.HDS` as a hard disk and the test disc to the CD-ROM drive (SCSI ID 6), and Human68k boots with the CD as drive D. ROMs must be placed in TwinX68's `BIOS` folder separately (not included in this kit).

Both test discs are recognized and play: the mixed `CD60_TEST_MIXED.BIN` + `CD60_TEST_MIXED.CUE` and the audio-only `CD60_TEST.WAV` + `CD60_TEST.CUE`. Note that stopping via `CDSTOP` did not take effect in version 1.0.4, but this was fixed in version 1.1.0, which reports `RESULT: STOPPED` (verified 2027-01-01).

## Acknowledgements

This kit stands on the following software and materials. Many thanks to their authors.

- [pix68k](https://github.com/j3tm0t0/pix68k) (j3tm0t0) — the X68000 emulator itself
- [pix68k fork](https://github.com/x68k-xvi/pix68k) (x68k-xvi) — the Windows build
- Human68k 3.02 and the IPL ROM — Sharp's free release, fetched via the X68000 LIBRARY
- CDDRV.SYS — CD-ROM driver, fetched via Vector
- CDC / CDCLUN (TNB Seisakusho) — the CD player
- [Shinonome fonts](http://openlab.ring.gr.jp/efont/dist/shinonome/) (efont project, public domain) — the source for the substitute CG ROM
- [XEiJ](http://stdkmd.net/xeij/) (Makoto Kamada) — referenced for the substitute CG ROM layout

This project was developed with Muse, Meta's personal AI agent (builds, emulator verification, and documentation).

If you are interested in a personal agent, you can try Muse here: https://muse.ai/join (enter the code **RARMB6** in Settings within 48 hours of joining, and both you and I receive bonus tokens)

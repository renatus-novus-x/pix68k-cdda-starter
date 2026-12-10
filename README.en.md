# pix68k-cdda-starter

[![pix68k (macOS)](https://github.com/renatus-novus-x/pix68k-cdda-starter/actions/workflows/build-pix68k-macos.yml/badge.svg?branch=main)](https://github.com/renatus-novus-x/pix68k-cdda-starter/actions/workflows/build-pix68k-macos.yml) [![pix68k (Ubuntu)](https://github.com/renatus-novus-x/pix68k-cdda-starter/actions/workflows/build-pix68k-ubuntu.yml/badge.svg?branch=main)](https://github.com/renatus-novus-x/pix68k-cdda-starter/actions/workflows/build-pix68k-ubuntu.yml) [![pix68k (Windows)](https://github.com/renatus-novus-x/pix68k-cdda-starter/actions/workflows/build-pix68k-windows.yml/badge.svg?branch=main)](https://github.com/renatus-novus-x/pix68k-cdda-starter/actions/workflows/build-pix68k-windows.yml)

[English](README.en.md) | [日本語](README.md)

A starter kit for trying CD-DA (CD audio track playback) on the pix68k X68000 emulator: setup guide, auto-generated Human68k HDD image, copyright-free test CD data, and CI builds for Windows, macOS and Ubuntu.

## What is this?

The CD-ROM emulation in [pix68k](https://github.com/j3tm0t0/pix68k) implements the CD-DA playback commands (PLAY AUDIO and friends). Actually hearing audio tracks, however, requires a Human68k environment with a CD-DA-capable CD-ROM driver installed, plus a CD image that contains audio tracks — and getting there is not obvious.

This repository automates that setup so you can boot the machine, start a CD player, and hear the test disc, reproducibly.

## Contents

- `cdda/` — a copyright-free CD-DA test disc
  - `CD60_TEST.WAV` + `CD60_TEST.CUE`: audio-only disc (5 audio tracks); this is the start scripts' default
  - `CD60_TEST_MIXED.BIN` + `CD60_TEST_MIXED.CUE`: data track (ISO 9660) plus 5 audio tracks, for also verifying CD-ROM data reading
  - See `cdda/TRACKS.txt` for the track list (test tones, a stereo check, an original arpeggio pattern, a frequency sweep). Everything is synthesized/generated; no third-party material is included.
  - File names follow a SCSI device naming scheme (device kind, SCSI ID, sector size): `HD00_1024` = hard disk, ID 0, 1024-byte sectors; `CD60` = CD, ID 6, LUN 0
- Setup guide with links to the required software — [docs/guide.en.md](docs/guide.en.md)
- Setup scripts (fetch the required software and Human68k, generate an HDD image, and boot)
  - Windows: `01-start.bat`; macOS / Ubuntu: `01-start.sh`
- GitHub Actions builds of pix68k (a fork for Windows; macOS / Ubuntu)
- pix68k build scripts (run the same steps as the workflows locally and place the binary in `work/bin/`)
  - Windows: `00-build_pix68k.bat`; macOS / Ubuntu: `00-build_pix68k.sh` (removal: `99-remove_build_env.bat` / `99-remove_build_env.sh`)

## Requirements

- pix68k itself (build it with the bundled build script `00-build_pix68k.bat` / `00-build_pix68k.sh`, or place a pre-built binary in `work/bin/` and use that. This repository does not redistribute built binaries via Releases or otherwise, and please do not redistribute a binary you obtained)
- An X68000 CG ROM image (not included in this repository. If you don't have one, the setup generates a substitute font ROM from the public-domain Shinonome fonts; a dump from your own machine takes priority when present. The scripts fetch the freely distributed IPL ROM)
- Human68k and the related software are fetched from their distributors by the setup scripts

## Usage

See the [setup guide](docs/guide.en.md) for details. In short:

1. Prepare pix68k — build it by running `00-build_pix68k.bat` (Windows) or `./00-build_pix68k.sh` (macOS / Ubuntu), or place a pre-built binary in `work/bin/`
2. Optionally place a CG ROM dumped from your own machine at `work/rom/CGROM.DAT`; a substitute is generated automatically otherwise
3. Run `01-start.bat` (Windows) or `./01-start.sh` (macOS / Ubuntu)

Once Human68k boots, the CD appears as drive D. `CDC /L` lists the tracks and `CDC ALL` plays them all.

## Status

The starter kit is complete and verified: on the X68030 configuration, Human68k boots, the CD data track is readable, and CD-DA playback through CDC is confirmed.

# pix68k-cdda-starter

[日本語](README.md)

A starter kit for trying CD-DA (CD audio track playback) on the pix68k X68000 emulator: setup guide, auto-generated Human68k HDD image, copyright-free test CD data, and CI builds for Windows, macOS and Ubuntu.

## What is this?

The CD-ROM emulation in [pix68k](https://github.com/j3tm0t0/pix68k) implements the CD-DA playback commands (PLAY AUDIO and friends). Actually hearing audio tracks, however, requires a Human68k environment with a CD-DA-capable CD-ROM driver installed, plus a CD image that contains audio tracks — and getting there is not obvious.

This repository automates that setup so you can boot the machine, start a CD player, and hear the test disc, reproducibly.

## Contents

- `cdda/` — a copyright-free CD-DA test disc
  - `CDDA_TEST.wav` + `CDDA_TEST.cue`: audio-only disc (5 audio tracks)
  - `CDDA_TEST_MIXED.bin` + `CDDA_TEST_MIXED.cue`: data track (ISO 9660) plus 5 audio tracks
  - See `cdda/TRACKS.txt` for the track list (test tones, a stereo check, an original arpeggio pattern, a frequency sweep). Everything is synthesized/generated; no third-party material is included.
- Setup guide with links to the required software — in preparation
- Setup scripts (fetch the required software and Human68k, generate an HDD image, and boot) — in preparation
  - Windows: `.bat`; macOS / Ubuntu: standard shell scripts
- GitHub Actions builds of pix68k (a fork for Windows; macOS / Ubuntu) — in preparation

## Requirements

- pix68k itself (can be built by this repository's GitHub Actions)
- X68000 IPL ROM / CG ROM images dumped from your own machine (not included in this repository)
- Human68k and the related software are fetched from their distributors by the setup scripts

## Status

Work in progress. The CD-DA test data and the repository skeleton are in place; scripts and CI builds are being added.

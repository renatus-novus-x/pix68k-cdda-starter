#!/usr/bin/env python3
"""Generate a substitute CGROM.DAT from the Shinonome font family.

The real X68000 CG ROM (font ROM) is not freely distributed, so this kit
cannot bundle it.  Instead, at setup time this script downloads the
Shinonome font family (public domain, The Electronic Font Open
Laboratory / efont project) and builds a CGROM.DAT with the same layout
as the real ROM.  Glyph shapes differ from the real hardware font, but
every size the X68000 uses is covered, so text displays correctly.

Layout (offsets from the start of the 786,432-byte image, which the CPU
sees at 0xF00000) follows XEiJ (X68000 Emulator in Java by Makoto
Kamada, http://stdkmd.net/xeij/), XEiJ.java FNT_ADDRESS_* constants and
its romCreateFont() packing (each row MSB-first, left-aligned,
ceil(width/8) bytes per row):

    0x00000  kanji 16x16   shnmk16.bdf as-is
    0x3A000  ANK 8x8       shnm8x16r.bdf, vertical nearest-neighbour shrink
    0x3A800  ANK 8x16      shnm8x16r.bdf as-is
    0x3B800  ANK 12x12     shnm6x12r.bdf, horizontal nearest-neighbour x2
    0x3D000  ANK 12x24     shnm8x16r.bdf, nearest-neighbour x1.5
    0x40000  kanji 24x24   shnmk16.bdf, nearest-neighbour x1.5

Kanji order: ku 1-8 (non-kanji, 752 glyphs), then ku 16-84 (JIS level
1+2 kanji, 6,486 glyphs), 94 ten each, in kuten order; ku 9-15 skipped.

Font source:
    http://openlab.ring.gr.jp/efont/dist/shinonome/shinonome-0.9.11p1.tar.bz2
    (Shinonome Font Family, public domain; see the LICENSE file in the
    archive. Original design by Yasuyuki Furukawa, maintained by efont.)

Usage:
    python3 gen_cgrom.py --work DIR --out FILE
"""

from __future__ import annotations

import argparse
import sys
import tarfile
import urllib.request
from pathlib import Path

ARCHIVE_URL = ("http://openlab.ring.gr.jp/efont/dist/shinonome/"
               "shinonome-0.9.11p1.tar.bz2")
ARCHIVE_NAME = "shinonome-0.9.11p1.tar.bz2"
EXTRACT_DIR = "shinonome-0.9.11"

CGROM_SIZE = 0xC0000
ADDR_KNJ16 = 0x00000
ADDR_ANK8X8 = 0x3A000
ADDR_ANK8X16 = 0x3A800
ADDR_ANK12X12 = 0x3B800
ADDR_ANK12X24 = 0x3D000
ADDR_KNJ24 = 0x40000
KU_LIST = list(range(1, 9)) + list(range(16, 85))
TEN_PER_KU = 94


# ---------------------------------------------------------------- BDF

class Glyph:
    __slots__ = ("w", "h", "xoff", "yoff", "rows")

    def __init__(self, w, h, xoff, yoff, rows):
        self.w, self.h, self.xoff, self.yoff, self.rows = w, h, xoff, yoff, rows


class Bdf:
    def __init__(self, text: str):
        self.fbb = (0, 0, 0, 0)
        self.glyphs: dict[int, Glyph] = {}
        lines = text.splitlines()
        i = 0
        while i < len(lines):
            line = lines[i]
            if line.startswith("FONTBOUNDINGBOX"):
                parts = line.split()
                self.fbb = tuple(int(v) for v in parts[1:5])
            elif line.startswith("STARTCHAR"):
                encoding = None
                bbx = None
                rows_hex: list[str] = []
                i += 1
                while i < len(lines) and not lines[i].startswith("ENDCHAR"):
                    cur = lines[i]
                    if cur.startswith("ENCODING"):
                        encoding = int(cur.split()[1])
                    elif cur.startswith("BBX"):
                        bbx = tuple(int(v) for v in cur.split()[1:5])
                    elif cur.startswith("BITMAP"):
                        i += 1
                        while i < len(lines) and not lines[i].startswith("ENDCHAR"):
                            rows_hex.append(lines[i].strip())
                            i += 1
                        break
                    i += 1
                if encoding is not None and encoding >= 0 and bbx:
                    w, h, xo, yo = bbx
                    rows = []
                    for hexrow in rows_hex[:h]:
                        bits = []
                        padded = hexrow.ljust((w + 7) // 8 * 2, "0")
                        for x in range(w):
                            byte = int(padded[(x >> 3) * 2:(x >> 3) * 2 + 2], 16)
                            bits.append((byte >> (7 - (x & 7))) & 1)
                        rows.append(bits)
                    self.glyphs[encoding] = Glyph(w, h, xo, yo, rows)
            i += 1

    def cell(self, code: int | None) -> list[list[int]]:
        fw, fh, fx, fy = self.fbb
        cell = [[0] * fw for _ in range(fh)]
        glyph = self.glyphs.get(code) if code is not None else None
        if glyph is None:
            return cell
        top = fh + fy - (glyph.yoff + glyph.h)
        left = glyph.xoff - fx
        for y in range(glyph.h):
            cy = top + y
            if 0 <= cy < fh:
                for x in range(glyph.w):
                    cx = left + x
                    if 0 <= cx < fw:
                        cell[cy][cx] = glyph.rows[y][x]
        return cell


def scale(cell, sw, sh, dw, dh):
    return [[cell[min(sh - 1, y * sh // dh)][min(sw - 1, x * sw // dw)]
             for x in range(dw)] for y in range(dh)]


def pack(cell, w, h) -> bytes:
    per_row = (w + 7) // 8
    out = bytearray(per_row * h)
    for y in range(h):
        for bi in range(per_row):
            b = 0
            for bit in range(8):
                x = bi * 8 + bit
                b = (b << 1) | (cell[y][x] if x < w else 0)
            out[y * per_row + bi] = b
    return bytes(out)


def write_kanji(buf, base, bdf: Bdf, cw, ch, sw, sh):
    per_char = (cw + 7) // 8 * ch
    idx = 0
    for ku in KU_LIST:
        for ten in range(1, TEN_PER_KU + 1):
            code = ((ku + 0x20) << 8) | (ten + 0x20)
            cell = bdf.cell(code)
            if (sw, sh) != (cw, ch):
                cell = scale(cell, sw, sh, cw, ch)
            buf[base + idx * per_char: base + (idx + 1) * per_char] = pack(cell, cw, ch)
            idx += 1


def write_ank(buf, base, bdf: Bdf, cw, ch, sw, sh):
    per_char = (cw + 7) // 8 * ch
    for code in range(256):
        cell = bdf.cell(code)
        if (sw, sh) != (cw, ch):
            cell = scale(cell, sw, sh, cw, ch)
        buf[base + code * per_char: base + (code + 1) * per_char] = pack(cell, cw, ch)


# ---------------------------------------------------------------- main

def ensure_fonts(work: Path) -> Path:
    fonts = work / "fonts" / EXTRACT_DIR / "bdf"
    if (fonts / "shnmk16.bdf").exists():
        print("have Shinonome fonts")
        return fonts
    dl = work / "dl"
    dl.mkdir(parents=True, exist_ok=True)
    archive = dl / ARCHIVE_NAME
    if not archive.exists() or archive.stat().st_size == 0:
        print(f"fetch {ARCHIVE_URL}")
        req = urllib.request.Request(ARCHIVE_URL,
                                     headers={"User-Agent": "pix68k-cdda-starter"})
        with urllib.request.urlopen(req) as resp, archive.open("wb") as fh:
            fh.write(resp.read())
    print("extract Shinonome fonts")
    with tarfile.open(archive, "r:bz2") as tar:
        tar.extractall(work / "fonts")
    if not (fonts / "shnmk16.bdf").exists():
        raise SystemExit("Shinonome extraction failed")
    return fonts


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--work", type=Path, required=True, help="work directory")
    ap.add_argument("--out", type=Path, required=True, help="output CGROM.DAT")
    args = ap.parse_args()

    fonts = ensure_fonts(args.work)
    knj = Bdf((fonts / "shnmk16.bdf").read_text(encoding="latin-1"))
    ank = Bdf((fonts / "shnm8x16r.bdf").read_text(encoding="latin-1"))
    ank6 = Bdf((fonts / "shnm6x12r.bdf").read_text(encoding="latin-1"))

    buf = bytearray(CGROM_SIZE)
    write_kanji(buf, ADDR_KNJ16, knj, 16, 16, 16, 16)
    write_ank(buf, ADDR_ANK8X8, ank, 8, 8, 8, 16)
    write_ank(buf, ADDR_ANK8X16, ank, 8, 16, 8, 16)
    write_ank(buf, ADDR_ANK12X12, ank6, 12, 12, 6, 12)
    write_ank(buf, ADDR_ANK12X24, ank, 12, 24, 8, 16)
    write_kanji(buf, ADDR_KNJ24, knj, 24, 24, 16, 16)

    args.out.parent.mkdir(parents=True, exist_ok=True)
    args.out.write_bytes(bytes(buf))
    print(f"generated substitute CGROM (Shinonome): {args.out} ({len(buf)} bytes)")
    print("note: glyph shapes differ from the real CG ROM; replace the file")
    print("with your own dump at any time to use the original font.")
    return 0


if __name__ == "__main__":
    sys.exit(main())

#!/usr/bin/env python3
"""Build the bootable Human68k SCSI HDD image (HD00_1024_CDDA.HDS) for pix68k-cdda-starter.

The image is a 40 MB SCSI disk image (HDS) in the X68SCSI1 format that
the X68030 built-in SCSI IPL expects:

    0x00000  header ('X68SCSI1', sector size / total sectors)
    0x00400  SCSI IPL (menu program, from Human68k FORMAT.X)
    0x00800  partition table ('X68K' + one 'Human68k' partition)
    0x00C00  SCSI device driver (SCHDISK, from FORMAT.X)
    0x08000  partition: partition IPL (BPB) + FAT16 x2 + root dir + data
             sector size 1024 bytes, cluster = 1 sector, root = 512 entries

The three embedded programs are extracted from FORMAT.X (in the
Human68k 3.02 staging tree, bin/format.x), exactly as pix68k's own
tests/x68k/make_scsi_hds.py does for its test images.  The earlier
SASI (HDF) layout cannot be booted from the built-in SCSI of an
X68030, and its IPL provides no SCSI IOCS for CDDRV.SYS.

Usage:
    python3 make_hdd.py --staging DIR --out FILE

The staging directory must contain:
    human/     extracted HUMAN302.LZH (Human68k 3.02 system files)
    cddrv.sys  CDDRV.SYS 0.09 (CD-ROM driver, CD-DA capable)
    cdc.x      CDC 1.10 (CD player)
    cdclun.x   CDCLUN (CDC companion tool)

CDSTOP.X (the CD-DA stop check program, source in ../cdstop/) is taken
from this repository and placed in the root of the image.
"""
import argparse
import hashlib
import os
import struct
import sys

SECTOR = 1024
ROOT_ENTRIES = 512
ENTRY_BYTES = 32
RESERVED_SECTORS = 1
FAT_COPIES = 2
MEDIA_BYTE = 0xF8
FAT16_LAST = 0xFFFF

SIZE_KB = 40 * 1024
PSTART_KB = 0x20
PART_SECTORS = SIZE_KB - PSTART_KB

FAT_DATE = ((2026 - 1980) << 9) | (12 << 5) | 9
FAT_TIME = (12 << 11) | (0 << 5) | 0

CONFIG_SYS = (
    "FILES     = 30\r\n"
    "BUFFERS   = 20 1024\r\n"
    "LASTDRIVE = Z:\r\n"
    "PROCESS   = 32 10 100\r\n"
    "KEY       = \\KEY.SYS\r\n"
    "USKCG     = \\USKCG.SYS\r\n"
    "BELL      = \\BEEP.SYS\r\n"
    "DEVICE    = \\SYS\\PRNDRV.SYS\r\n"
    "DEVICE    = \\SYS\\RSDRV.SYS\r\n"
    "DEVICE    = \\SYS\\FLOAT2.X\r\n"
    "DEVICE    = \\SYS\\FDDEVICE.X\r\n"
    "DEVICE    = \\SYS\\HISTORY.X /D\\HIS\\ /SH2,8,4\r\n"
    "DEVICE    = \\CDDRV.SYS /I6 /B64\r\n"
    "ENVSET    = 512 \\STARTUP.ENV\r\n"
    "EXCONFIG  = \\SYS\\CONFIGED.X\r\n"
    "\x1a"
).encode("ascii")

AUTOEXEC_BAT = (
    "ECHO OFF\r\n"
    "PATH A:\\;A:\\SYS;A:\\BIN;A:\\BASIC2;A:\\ETC;\r\n"
    "ECHO  pix68k-cdda-starter\r\n"
    "ECHO  CD-DA test disc is on SCSI ID 6 (drive letter assigned by CDDRV).\r\n"
    "ECHO  Type  CDC  to start the CD player.\r\n"
    "ECHO  Type  CDSTOP  to check that CD-DA stop works.\r\n"
).encode("ascii")

CDSTOP_PATH = os.path.join(os.path.dirname(os.path.abspath(__file__)),
                           "..", "cdstop", "CDSTOP.X")


def fat16_layout(sectors):
    root_sectors = ROOT_ENTRIES * ENTRY_BYTES // SECTOR
    after_root = sectors - RESERVED_SECTORS - root_sectors
    values = after_root - FAT_COPIES + 2
    fat_sectors = max(1, (values * 2 + SECTOR - 1) // SECTOR)
    return fat_sectors, after_root - FAT_COPIES * fat_sectors


class Fat16Writer:
    def __init__(self, img, part_offset, sectors, fat_sectors, clusters):
        self._img = img
        self._fat_at = part_offset + RESERVED_SECTORS * SECTOR
        self._fat_bytes = fat_sectors * SECTOR
        self._root_at = self._fat_at + FAT_COPIES * self._fat_bytes
        self._data_at = self._root_at + ROOT_ENTRIES * ENTRY_BYTES
        if self._data_at + clusters * SECTOR > part_offset + sectors * SECTOR:
            raise ValueError("FAT and clusters do not fit in partition")
        self.fat = [MEDIA_BYTE << 8 | 0xFF, FAT16_LAST] + [0] * clusters
        self._unused = 2

    def _take(self, count):
        head = self._unused
        if head + count > len(self.fat):
            raise ValueError("out of clusters")
        for cluster in range(head, head + count - 1):
            self.fat[cluster] = cluster + 1
        self.fat[head + count - 1] = FAT16_LAST
        self._unused = head + count
        return head

    def _put(self, first, content):
        at = self._data_at + (first - 2) * SECTOR
        self._img[at:at + len(content)] = content

    def write_dir(self, tree, cluster, root_flag):
        table = bytearray()
        if root_flag:
            if len(tree) > ROOT_ENTRIES:
                raise ValueError("too many root entries")
            here = 0
        else:
            here = self._take(((len(tree) + 2) * ENTRY_BYTES + SECTOR - 1) // SECTOR)
            for dots, target in ((b".", here), (b"..", cluster)):
                table += struct.pack("<11sB14xHI", dots.ljust(11), 0x10, target, 0)
        for entry, content in tree:
            if isinstance(content, list):
                first, size = self.write_dir(content, here, False), 0
            else:
                size = len(content)
                first = self._take((size + SECTOR - 1) // SECTOR) if size else 0
                if size:
                    self._put(first, content)
            table += entry[0:26] + struct.pack("<HI", first, size)
        if root_flag:
            self._img[self._root_at:self._root_at + len(table)] = table
        else:
            self._put(here, table)
        return here

    def finish(self):
        packed = struct.pack(f">{len(self.fat)}H", *self.fat)
        for copy in range(FAT_COPIES):
            at = self._fat_at + copy * self._fat_bytes
            self._img[at:at + len(packed)] = packed


def make_entry(name, attr=0x20):
    """32-byte directory entry for a Human68k 18.3 name."""
    if "." in name:
        base, ext = name.rsplit(".", 1)
    else:
        base, ext = name, ""
    ok = set("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_+-")
    if not (1 <= len(base) <= 18 and len(ext) <= 3
            and all(ch in ok for ch in base) and all(ch in ok for ch in ext)):
        raise ValueError("bad name: %r" % name)
    e = bytearray(32)
    e[0:11] = (base[:8].ljust(8) + ext.ljust(3)).encode("ascii")
    e[11] = attr
    e[12:22] = base[8:].ljust(10, "\x00").encode("ascii")
    struct.pack_into("<H", e, 22, FAT_TIME)
    struct.pack_into("<H", e, 24, FAT_DATE)
    return bytes(e)


def extract_scsi_parts(format_x):
    body = format_x[0x40:]
    ipl_at = body.find(b"X68000 SCSI DISK IPL MENU")
    ipl = body.rfind(b"\x60\x00\x00\xca", 0, ipl_at)
    drv = body.find(b"\xff\xff\xff\xff\x40\x00")
    while drv >= 0 and body[drv + 14:drv + 22] != b"\x01SCHDISK":
        drv = body.find(b"\xff\xff\xff\xff\x40\x00", drv + 1)
    part_at = body.find(b"\x60\x24SHARP/KG")
    if ipl_at < 0 or ipl <= 0 or drv <= 0 or part_at < 0:
        raise SystemExit("SCSI IPL / driver not found in FORMAT.X")
    scsi_ipl = body[ipl:ipl + 1000]
    driver = body[drv:drv + 0x3358]
    part_ipl = body[part_at:part_at + 0x2C6] + bytes(0x400 - 0x2C6)
    return scsi_ipl, driver, part_ipl


def build_tree(staging):
    human_dir = os.path.join(staging, "human")

    def rd(path):
        with open(path, "rb") as f:
            return f.read()

    want = {}

    def file_node(name, data, key):
        want[key] = data
        return (make_entry(name), data)

    def dir_node(hostdir, prefix):
        nodes = []
        for name in sorted(os.listdir(hostdir)):
            path = os.path.join(hostdir, name)
            uname = name.upper()
            if os.path.isdir(path):
                nodes.append((make_entry(uname, 0x10),
                              dir_node(path, prefix + uname + "/")))
            else:
                data = rd(path)
                nodes.append(file_node(uname, data, prefix + uname))
        return nodes

    root = []
    # HUMAN.SYS must be first.
    root.append(file_node("HUMAN.SYS", rd(os.path.join(human_dir, "human.sys")), "HUMAN.SYS"))
    root.append((make_entry("Human68k", 0x08), b""))
    root.append(file_node("CONFIG.SYS", CONFIG_SYS, "CONFIG.SYS"))
    root.append(file_node("AUTOEXEC.BAT", AUTOEXEC_BAT, "AUTOEXEC.BAT"))
    for fn in ("key.sys", "uskcg.sys", "beep.sys", "startup.env", "command.x"):
        root.append(file_node(fn.upper(), rd(os.path.join(human_dir, fn)), fn.upper()))
    root.append(file_node("CDDRV.SYS", rd(os.path.join(staging, "cddrv.sys")), "CDDRV.SYS"))
    root.append(file_node("CDC.X", rd(os.path.join(staging, "cdc.x")), "CDC.X"))
    root.append(file_node("CDCLUN.X", rd(os.path.join(staging, "cdclun.x")), "CDCLUN.X"))
    root.append(file_node("CDSTOP.X", rd(CDSTOP_PATH), "CDSTOP.X"))
    for bn in os.listdir(os.fsencode(human_dir)):
        if bn.endswith(b".txt") and not all(32 <= b < 127 for b in bn):
            root.append(file_node("LICENSE.TXT",
                                  rd(os.path.join(os.fsencode(human_dir), bn)),
                                  "LICENSE.TXT"))
    for dname in ("sys", "bin", "ask", "his", "etc", "basic2"):
        root.append((make_entry(dname.upper(), 0x10),
                     dir_node(os.path.join(human_dir, dname), dname.upper() + "/")))
    # Expected contents for verification (originals of CONFIG/AUTOEXEC excluded)
    for base, _dirs, files in os.walk(human_dir):
        for fn in files:
            p = os.path.join(base, fn)
            rel = os.path.relpath(p, human_dir).replace(os.sep, "/").upper()
            if rel in ("CONFIG.SYS", "AUTOEXEC.BAT"):
                continue
            if not all(32 <= ord(ch) < 127 for ch in rel):
                continue
            want.setdefault(rel, rd(p))
    return root, want


def verify(img_bytes, want):
    fat_sectors, _clusters = fat16_layout(PART_SECTORS)
    part = PSTART_KB * 1024
    fat_at = part + SECTOR
    root_at = fat_at + FAT_COPIES * fat_sectors * SECTOR
    data_at = root_at + ROOT_ENTRIES * ENTRY_BYTES

    def fat_get(c):
        return struct.unpack_from(">H", img_bytes, fat_at + c * 2)[0]

    def chain(c):
        out = []
        while 2 <= c < 0xFFF8:
            out.append(c)
            c = fat_get(c)
        return out

    def name_of(e):
        base = e[0:8].decode("ascii").rstrip()
        ext = e[8:11].decode("ascii").rstrip()
        over = e[12:22].decode("ascii").strip("\x00").rstrip()
        return (base + over) + ("." + ext if ext else "")

    got = {}

    def walk(entries_bytes, prefix):
        for i in range(0, len(entries_bytes), 32):
            e = entries_bytes[i:i + 32]
            if len(e) < 32 or e[0] == 0x00:
                break
            if e[0] == 0xE5:
                continue
            nm = name_of(e)
            if nm in (".", ".."):
                continue
            cl = struct.unpack_from("<H", e, 26)[0]
            sz = struct.unpack_from("<I", e, 28)[0]
            if e[11] & 0x08:
                continue
            if e[11] & 0x10:
                data = b"".join(bytes(img_bytes[data_at + (c - 2) * SECTOR:
                                                 data_at + (c - 1) * SECTOR])
                                for c in chain(cl))
                walk(data, prefix + nm + "/")
            else:
                data = b"".join(bytes(img_bytes[data_at + (c - 2) * SECTOR:
                                                 data_at + (c - 1) * SECTOR])
                                for c in chain(cl))[:sz]
                got[prefix + nm] = data

    walk(bytes(img_bytes[root_at:root_at + ROOT_ENTRIES * ENTRY_BYTES]), "")
    bad = [k for k, v in want.items() if got.get(k.upper()) != v]
    return got, bad


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--staging", required=True)
    ap.add_argument("--out", required=True)
    args = ap.parse_args()

    human_dir = os.path.join(args.staging, "human")
    for p in (human_dir, os.path.join(args.staging, "cddrv.sys"),
              os.path.join(args.staging, "cdc.x"),
              os.path.join(args.staging, "cdclun.x"),
              os.path.join(human_dir, "bin", "format.x")):
        if not os.path.exists(p):
            sys.exit("missing staging input: " + p)
    if not os.path.exists(CDSTOP_PATH):
        sys.exit("missing CDSTOP.X: " + CDSTOP_PATH)

    with open(os.path.join(human_dir, "bin", "format.x"), "rb") as f:
        scsi_ipl, driver, part_ipl = extract_scsi_parts(f.read())

    tree, want = build_tree(args.staging)

    img = bytearray(SIZE_KB * 1024)
    hdr = bytearray(0x400)
    hdr[0:8] = b"X68SCSI1"
    struct.pack_into(">HI", hdr, 8, 512, SIZE_KB * 2)
    hdr[14] = 1
    s = b"Human68K SCSI-DISK by Keisoku Giken"
    hdr[16:16 + len(s)] = s
    img[0:0x400] = hdr
    img[0x400:0x400 + len(scsi_ipl)] = scsi_ipl
    pt = bytearray(0x400)
    struct.pack_into(">4sIII", pt, 0, b"X68K", SIZE_KB, SIZE_KB, SIZE_KB)
    struct.pack_into(">8sII", pt, 0x10, b"Human68k", PSTART_KB, PART_SECTORS)
    img[0x800:0xC00] = pt
    img[0xC00:0xC00 + len(driver)] = driver

    part = PSTART_KB * 1024
    fat_sectors, clusters = fat16_layout(PART_SECTORS)
    p = bytearray(part_ipl)
    struct.pack_into(">HBBHHHBBII", p, 0x12, SECTOR, 1, 2, 1,
                     ROOT_ENTRIES, 0, 0xF7, fat_sectors, PART_SECTORS, PSTART_KB)
    img[part:part + 0x400] = p
    w = Fat16Writer(img, part, PART_SECTORS, fat_sectors, clusters)
    w.fat[0] = 0xF7FF
    w.fat[1] = 0xFF00
    w.write_dir(tree, 0, True)
    w.finish()

    with open(args.out, "wb") as f:
        f.write(img)

    got, bad = verify(bytes(img), want)
    print("files in image:", len(got), "/ expected:", len(want))
    print("mismatches:", bad if bad else "none")
    print("image:", args.out, len(img), "bytes, sha256",
          hashlib.sha256(img).hexdigest()[:16])
    assert not bad


if __name__ == "__main__":
    main()

#!/usr/bin/env python3
"""Download and stage everything pix68k-cdda-starter needs.

Downloads (all free distributions, fetched from their official sources):
  - Human68k 3.02 system files   X68000 LIBRARY (Sharp free release)
  - IPLROM30.DAT (X68030 IPL ROM) X68000 LIBRARY (Sharp free release)
  - CDDRV.SYS 0.09 (CD-ROM driver, CD-DA capable)  Vector
  - CDC 1.10 + CDCLUN (CD player)                  TNB Seisakusho

CGROM.DAT is NOT freely distributed anywhere. If it is missing, a
substitute font ROM is generated from the Shinonome fonts (public
domain) by tools/gen_cgrom.py; a real dump placed in rom/ always
takes priority and is never overwritten.

Staging layout (under work/):
  dl/         downloaded .LZH archives (kept for re-runs)
  staging/    human/, cddrv.sys, cdc.x, cdclun.x  (input for make_hdd.py)
  rom/        IPLROM30.DAT (+ user-supplied CGROM.DAT)

LZH extraction tries each tool found, in order: lha, 7z, bsdtar, tar.
On Windows, the built-in tar.exe (bsdtar) reads these LZH archives.
The bsdtar bundled with macOS cannot extract them (the -lh5- archives
fail with "bsdtar: (null)"), so on macOS install `lhasa` via Homebrew
(`brew install lhasa`); 00-build_pix68k.sh installs it for you.
Even lhasa cannot create the one member whose name is raw Shift_JIS
on a UTF-8 filesystem; extract() keeps its partial result and
repair_license_txt() recovers that member via stdout.
On Ubuntu, install `lhasa` (or `libarchive-tools`) if none is present.
"""
import http.cookiejar
import os
import re
import shutil
import subprocess
import sys
import urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
WORK = os.path.join(ROOT, "work")
DL = os.path.join(WORK, "dl")
STG = os.path.join(WORK, "staging")
ROM = os.path.join(WORK, "rom")

UA = {"User-Agent": "Mozilla/5.0 (pix68k-cdda-starter fetch)"}

URLS = {
    "HUMAN302.LZH":
        "http://retropc.net/x68000/software/sharp/human302/HUMAN302.LZH",
    "X68BIOS3.LZH":
        "http://retropc.net/x68000/software/sharp/x68bios/X68BIOS3.LZH",
    "CDC110F.LZH":
        "https://xn--tnb-k69dq77f996c.com/FSW/CDC110F.LZH",
    "CDCLUN70.LZH":
        "https://xn--tnb-k69dq77f996c.com/FSW/CDCLUN70.LZH",
}
VECTOR_FILE_PAGE = \
    "https://www.vector.co.jp/download/file/x68/hardware/fh037596.html"


def download(url, dest, opener=None):
    if os.path.exists(dest) and os.path.getsize(dest) > 0:
        print("have", os.path.basename(dest))
        return
    print("fetch", url)
    req = urllib.request.Request(url, headers=UA)
    op = opener or urllib.request.build_opener()
    with op.open(req, timeout=60) as r, open(dest, "wb") as f:
        shutil.copyfileobj(r, f)


def fetch_vector():
    """Vector forbids hot-linking: fetch the file page with a cookie
    jar, extract the one-time dlgw.php URL, then fetch it in the
    same session with the page as Referer."""
    dest = os.path.join(DL, "cddrv009.lzh")
    if os.path.exists(dest) and os.path.getsize(dest) > 0:
        print("have cddrv009.lzh")
        return
    print("fetch", VECTOR_FILE_PAGE)
    jar = http.cookiejar.CookieJar()
    op = urllib.request.build_opener(
        urllib.request.HTTPCookieProcessor(jar))
    req = urllib.request.Request(VECTOR_FILE_PAGE, headers=UA)
    with op.open(req, timeout=60) as r:
        page = r.read().decode("utf-8", "replace")
    m = re.search(r"https://ftp\.vector\.co\.jp/dlgw\.php\?pm=[^\"']+", page)
    if not m:
        sys.exit("could not find Vector download URL; "
                 "download cddrv009.lzh manually from " + VECTOR_FILE_PAGE)
    req = urllib.request.Request(m.group(0),
                                 headers={**UA, "Referer": VECTOR_FILE_PAGE})
    with op.open(req, timeout=60) as r, open(dest, "wb") as f:
        shutil.copyfileobj(r, f)
    with open(dest, "rb") as f:
        head = f.read(64)
    if b"-lh" not in head:
        os.unlink(dest)
        sys.exit("Vector download did not return an LZH archive; "
                 "download cddrv009.lzh manually from " + VECTOR_FILE_PAGE)
    print("have cddrv009.lzh")


def extractors():
    found = []
    for name in ("lha", "7z", "bsdtar", "tar"):
        p = shutil.which(name)
        if p and all(p != q for _n, q in found):
            found.append((name, p))
    return found


def _has_files(destdir):
    for _dp, _dn, fn in os.walk(destdir):
        if fn:
            return True
    return False


def extract(archive, destdir):
    os.makedirs(destdir, exist_ok=True)
    tried = []
    for name, path in extractors():
        if name == "lha":
            cmd = [path, "xq", archive]
            rc = subprocess.run(cmd, cwd=destdir,
                                stdout=subprocess.DEVNULL).returncode
        elif name in ("bsdtar", "tar"):
            cmd = [path, "-xf", archive, "-C", destdir]
            rc = subprocess.run(cmd, stdout=subprocess.DEVNULL).returncode
        else:
            cmd = [path, "x", "-y", "-o" + destdir, archive]
            rc = subprocess.run(cmd, stdout=subprocess.DEVNULL).returncode
        if rc == 0:
            print("extract", os.path.basename(archive), "with", name)
            return
        if name == "lha" and _has_files(destdir):
            # lhasa on a UTF-8 filesystem (macOS APFS) cannot create
            # members whose names are raw Shift_JIS bytes, and exits
            # non-zero even though every other member extracted fine.
            # Keep the partial extraction: the caller verifies the
            # files it actually needs, and repair_license_txt()
            # recovers the one member known to be affected.
            print("extract", os.path.basename(archive),
                  "with lha (partial: a member with a non-UTF-8 "
                  "file name could not be created)")
            return
        tried.append(name)
        # A failed tool may have left a partial extraction behind;
        # clear it so the next tool (and the caller's "already
        # staged" check) never mistakes it for a complete one.
        shutil.rmtree(destdir, ignore_errors=True)
        os.makedirs(destdir, exist_ok=True)
    if tried:
        print("tried and failed:", ", ".join(tried))
    if sys.platform == "darwin":
        hint = ("On macOS the bundled bsdtar cannot extract these LZH "
                "archives. Install lhasa with Homebrew and try again:\n"
                "  brew install lhasa")
    elif sys.platform.startswith("linux"):
        hint = ("Install lhasa and try again:\n"
                "  sudo apt install lhasa")
    else:
        hint = "Install one of: lhasa (lha), bsdtar/libarchive, 7-Zip."
    sys.exit("could not extract " + os.path.basename(archive) + "\n" + hint)


def find_file(base, want_lower):
    for dirpath, _dirs, files in os.walk(base):
        for fn in files:
            if fn.lower() == want_lower:
                return os.path.join(dirpath, fn)
    return None


def repair_license_txt():
    """HUMAN302.LZH contains one member whose name is raw Shift_JIS
    (the license text, "許諾条件.txt" when decoded). On a UTF-8
    filesystem lhasa cannot create that file, so it is missing after
    extraction. Recover its contents through lha's print-to-stdout
    mode, which needs no file name, and store it under its decoded
    name; make_hdd.py picks up any non-ASCII .txt in the human/
    root and stores it in the image as LICENSE.TXT."""
    human_dir = os.path.join(STG, "human")
    if not os.path.isdir(human_dir):
        return
    for bn in os.listdir(os.fsencode(human_dir)):
        if bn.endswith(b".txt") and not all(32 <= b < 127 for b in bn):
            return  # already there
    lha = shutil.which("lha")
    if not lha:
        return
    out = subprocess.run([lha, "pq", os.path.join(DL, "HUMAN302.LZH"),
                          "*.txt"], capture_output=True)
    if out.returncode == 0 and out.stdout:
        with open(os.path.join(human_dir, "許諾条件.txt"), "wb") as f:
            f.write(out.stdout)
        print("staged human/許諾条件.txt (recovered via lha stdout)")


def main():
    for d in (DL, STG, ROM):
        os.makedirs(d, exist_ok=True)
    for fn, url in URLS.items():
        download(url, os.path.join(DL, fn))
    fetch_vector()

    tmp = os.path.join(WORK, "extract")
    jobs = [
        ("HUMAN302.LZH", os.path.join(STG, "human"), None),
        ("cddrv009.lzh", os.path.join(tmp, "cddrv"), ("cddrv.sys", "cddrv.sys")),
        ("CDC110F.LZH", os.path.join(tmp, "cdc"), ("cdc.x", "cdc.x")),
        ("CDCLUN70.LZH", os.path.join(tmp, "cdclun"),
         ("cdclun.x", "cdclun.x")),
        ("X68BIOS3.LZH", os.path.join(tmp, "ipl30"), None),
    ]
    for arc, dest, copy in jobs:
        if copy and os.path.exists(os.path.join(STG, copy[1])):
            continue
        if not copy and os.path.isdir(dest) and os.listdir(dest):
            continue
        extract(os.path.join(DL, arc), dest)
        if copy:
            src = find_file(dest, copy[0])
            if not src:
                sys.exit("file not found in %s: %s" % (arc, copy[0]))
            shutil.copyfile(src, os.path.join(STG, copy[1]))
            print("staged", copy[1])

    repair_license_txt()

    ipl = find_file(os.path.join(tmp, "ipl30"), "iplrom30.dat")
    if ipl and not os.path.exists(os.path.join(ROM, "IPLROM30.DAT")):
        shutil.copyfile(ipl, os.path.join(ROM, "IPLROM30.DAT"))
        print("staged rom/IPLROM30.DAT")

    cg = os.path.join(ROM, "CGROM.DAT")
    if os.path.exists(cg):
        print("have rom/CGROM.DAT")
    else:
        gen = os.path.join(os.path.dirname(os.path.abspath(__file__)),
                           "gen_cgrom.py")
        rc = subprocess.run([sys.executable, gen,
                             "--work", WORK, "--out", cg]).returncode
        if rc != 0 or not os.path.exists(cg):
            print()
            print("NOTE: rom/CGROM.DAT is missing and substitute "
                  "generation failed.")
            print("The X68000 CG ROM (font ROM) is not freely distributed.")
            print("Dump it from your own machine and place it at:")
            print("  " + cg)
    print("fetch done.")


if __name__ == "__main__":
    main()

#!/bin/sh
# pix68k-cdda-starter: fetch everything, build the HDD image, and boot.
# Works on macOS (zsh/bash) and Ubuntu (bash/dash). Re-running is safe:
# downloads are cached under work/.
set -eu
cd "$(dirname "$0")"

PY=$(command -v python3 || true)
if [ -z "$PY" ]; then
    echo "python3 is required but was not found." >&2
    exit 1
fi

"$PY" tools/fetch.py
"$PY" tools/make_hdd.py --staging work/staging --out work/CDDA.HDS

cat > work/pix68k.cfg <<'EOF'
cpu=68030
sc0=CDDA.HDS
cd=../cdda/CDDA_TEST_MIXED.cue
cd_id=6
EOF

if [ ! -f work/rom/CGROM.DAT ]; then
    echo
    echo "CGROM.DAT is missing. The X68000 CG ROM (font ROM) is not"
    echo "freely distributed, so this kit cannot download it."
    echo "Dump it from your own machine and place it at:"
    echo "  $(pwd)/work/rom/CGROM.DAT"
    echo "then run ./start.sh again."
    exit 1
fi

PIX=""
for c in ${PIX68K:-} ./pix68k ./pix68k.exe "$(command -v pix68k || true)"; do
    if [ -n "$c" ] && [ -x "$c" ]; then
        PIX="$c"
        break
    fi
done
if [ -z "$PIX" ]; then
    echo
    echo "pix68k binary not found. Get one from this repository's"
    echo "GitHub Actions artifacts (pix68k-windows / pix68k-macos /"
    echo "pix68k-ubuntu) or from the pix68k releases, place 'pix68k'"
    echo "next to this script (or set the"
    echo "PIX68K environment variable), and run ./start.sh again."
    exit 1
fi

echo "starting pix68k..."
exec "$PIX" --config work/pix68k.cfg -r work/rom

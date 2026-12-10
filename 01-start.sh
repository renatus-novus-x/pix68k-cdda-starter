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
"$PY" tools/make_hdd.py --staging work/staging --out work/HD00_1024_CDDA.HDS

cat > work/pix68k.cfg <<'EOF'
cpu=68030
ram=4
sc0=HD00_1024_CDDA.HDS
cd=../cdda/CD60_TEST.CUE
cd_id=6
EOF

if [ ! -f work/rom/CGROM.DAT ]; then
    echo
    echo "CGROM.DAT is missing. The X68000 CG ROM (font ROM) is not"
    echo "freely distributed, so this kit cannot download it."
    echo "Dump it from your own machine and place it at:"
    echo "  $(pwd)/work/rom/CGROM.DAT"
    echo "then run ./01-start.sh again."
    exit 1
fi

PIX=""
for c in ${PIX68K:-} work/bin/pix68k work/bin/pix68k.exe ./pix68k ./pix68k.exe "$(command -v pix68k || true)"; do
    if [ -n "$c" ] && [ -x "$c" ]; then
        PIX="$c"
        break
    fi
done
if [ -z "$PIX" ]; then
    echo
    echo "pix68k binary not found. Build pix68k following the"
    echo "workflow files (.github/workflows/build-pix68k-*.yml),"
    echo "place 'pix68k' next to this script (or set the"
    echo "PIX68K environment variable), and run ./01-start.sh again."
    exit 1
fi

echo "starting pix68k..."
exec "$PIX" --config work/pix68k.cfg -r work/rom

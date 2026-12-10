#!/bin/sh
# Build pix68k (upstream j3tm0t0/pix68k v0.2.10, SDL2 host build) for
# macOS / Ubuntu and place the binary in work/bin/, where 01-start.sh
# looks for it. The steps mirror .github/workflows/build-pix68k-*.yml.
# No Visual Studio or Xcode is required (command line tools suffice).
set -eu
cd "$(dirname "$0")"

SRC=work/src/pix68k
BUILD=work/src/build
mkdir -p work/bin work/src

OS=$(uname -s)
if [ "$OS" = "Linux" ]; then
    if ! command -v cmake >/dev/null || ! command -v ninja >/dev/null \
       || ! ls /usr/include/SDL2/SDL.h >/dev/null 2>&1; then
        echo "Installing build dependencies (sudo apt-get)..."
        sudo apt-get update
        sudo apt-get install -y build-essential cmake ninja-build libsdl2-dev git
    fi
elif [ "$OS" = "Darwin" ]; then
    if ! command -v brew >/dev/null; then
        echo "Homebrew is required on macOS. Install it from https://brew.sh/ and run this script again." >&2
        exit 1
    fi
    brew install sdl2 cmake ninja git lhasa
else
    echo "Unsupported OS: $OS (use 00-build_pix68k.bat on Windows)" >&2
    exit 1
fi

VER=v0.2.10
if [ -d "$SRC/.git" ]; then
    # Update an existing clone (possibly of an older release) to $VER.
    git -C "$SRC" fetch --depth 1 origin tag "$VER"
    git -C "$SRC" checkout -f "$VER"
else
    git clone --depth 1 --branch "$VER" https://github.com/j3tm0t0/pix68k.git "$SRC"
fi

cmake -S "$SRC" -B "$BUILD" -G Ninja -DCMAKE_BUILD_TYPE=Release
cmake --build "$BUILD" -j
cp "$BUILD/pix68k" work/bin/pix68k
echo "Built: work/bin/pix68k"

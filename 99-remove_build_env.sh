#!/bin/sh
# Remove the pix68k build artifacts created by 00-build_pix68k.sh
# (work/src and work/bin). The OS packages installed as dependencies
# (SDL2, cmake, ninja, ...) are general-purpose tools also used by
# other software, so they are left in place. To remove them too:
#   Ubuntu: sudo apt-get remove libsdl2-dev cmake ninja-build
#   macOS:  brew uninstall sdl2 cmake ninja
set -eu
cd "$(dirname "$0")"
printf "Remove work/src and work/bin? [y/N] "
read -r ans
case "$ans" in
    y|Y)
        rm -rf work/src work/bin
        echo "Removed work/src and work/bin."
        ;;
    *)
        echo "Skipped."
        ;;
esac

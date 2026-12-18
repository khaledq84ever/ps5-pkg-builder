#!/usr/bin/env bash
# Build a PS5 debug PKG (FPKG) from a homebrew folder.
#
# Usage: build-pkg.sh <source-folder> <output.pkg> [--drm free|standard|upgradable|keep]
#
# <source-folder> must contain:
#   eboot.bin            fake-signed PS5 ELF (built with ps5-payload-sdk)
#   sce_sys/param.json   with titleId + contentId + titleName
#   sce_sys/icon0.png    (optional)
#   any other app files
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
root="$(dirname "$here")"
packwright="$root/tools/packwright.AppImage"
sdk_zip="$root/tools/ps5-payload-sdk.zip"
sdk="${PS5_PAYLOAD_SDK:-$root/sdk}"

if [[ $# -lt 2 ]]; then
    echo "usage: $0 <source-folder> <output.pkg> [extra packwright convert options...]" >&2
    exit 2
fi

src="$(realpath "$1")"
out="$(realpath -m "$2")"
shift 2

if [[ ! -f "$src/eboot.bin" ]]; then
    echo "error: $src/eboot.bin not found (build the app with ps5-payload-sdk first)" >&2
    exit 1
fi
if [[ ! -f "$src/sce_sys/param.json" ]]; then
    echo "error: $src/sce_sys/param.json not found (needs titleId and contentId)" >&2
    exit 1
fi

mkdir -p "$(dirname "$out")"

if [[ ! -f "$packwright" ]]; then
    echo "error: $packwright missing (download from https://github.com/itsmemac/Packwright/releases)" >&2
    exit 1
fi

# Packwright ships experimental FPKG output; run headless and verify afterwards.
"$packwright" --appimage-extract-and-run convert "$src" --to pkg -o "$out" --overwrite "$@"
"$packwright" --appimage-extract-and-run verify "$out"
"$packwright" --appimage-extract-and-run info "$out"

echo
echo "Built: $out"

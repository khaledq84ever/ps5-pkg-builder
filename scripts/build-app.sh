#!/usr/bin/env bash
# Build a PS5 homebrew app (ELF -> fake-signed eboot.bin -> debug PKG).
#
# Usage:
#   build-app.sh <app-dir>
#
# <app-dir> must contain:
#   main.c              freestanding app source (PS5 syscalls; no libc required)
#   sce_sys/param.json  with titleId, contentId and titleName
#   sce_sys/icon0.png   optional icon
#
# Output:
#   <app-dir>/eboot.bin (fake-signed, produced via the SDK's make_fself.py)
#   <app-dir>/out/<app>.pkg (verified debug PKG)
#
# Requirements:
#   - docker with image silkeh/clang:18-bookworm (clang-18 lld make python3)
#   - sdk/ present in this repo (extracted from tools/ps5-payload-sdk.zip)
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
root="$(dirname "$here")"
sdk="$root/sdk"
packwright="$root/tools/packwright.AppImage"

if [[ $# -lt 1 ]]; then
    echo "usage: $0 <app-dir>" >&2
    exit 2
fi

app="$(realpath "$1")"

if [[ ! -d "$sdk/bin" ]]; then
    echo "error: SDK not found at $sdk (extract tools/ps5-payload-sdk.zip there)" >&2
    exit 1
fi
if [[ ! -f "$app/sce_sys/param.json" ]]; then
    echo "error: $app/sce_sys/param.json missing (needs titleId and contentId)" >&2
    exit 1
fi
if [[ ! -f "$app/main.c" ]]; then
    echo "error: $app/main.c missing" >&2
    exit 1
fi

# The SDK's AUTHINFO blob (fake auth id) from install_app/Makefile.
AUTHINFO="00 00 00 00 00 00 00 00 00 00 00 00 00 1C 00 40 00 FF 00 00 00 00 00 80 00 \
00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 80 00 40 00 40 00 00 \
00 00 00 00 00 80 00 00 00 00 00 00 00 08 00 40 FF FF 00 00 00 F0 00 00 00 \
00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 \
00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 \
00 00 00 00 00 00 00 00 00 00 00"

# 1. Compile main.c as a freestanding static PS5 ELF and fake-sign it into eboot.bin.
#    Output goes to a temp build dir; only eboot.bin is written into the app folder.
build="$(mktemp -d)"
trap 'rm -rf "$build"' EXIT
cp "$app/main.c" "$build/main.c"

docker run --rm \
    -v "$sdk":/sdk:ro \
    -v "$build":/build \
    -w /build \
    -e AUTHINFO="$AUTHINFO" \
    silkeh/clang:18-bookworm bash -c '
set -e
export PS5_PAYLOAD_SDK=/sdk
cp /sdk/samples/install_app/eboot.x /sdk/samples/install_app/make_fself.py .
/sdk/bin/prospero-clang -c -Wall -g -ffreestanding -o main.o main.c
/sdk/bin/prospero-lld --static -T eboot.x -o app.elf main.o
python3 make_fself.py --ptype fake \
  --paid 0x3800000000000022 --auth-info "$AUTHINFO" \
  --app-version 0x07590001 --fw-version 0x07590001 \
  app.elf eboot.bin
'
cp "$build/eboot.bin" "$app/eboot.bin"

# 2. Stage the app folder (exclude build outputs) and build the debug PKG.
stage="$build/stage"
mkdir -p "$stage"
tar -C "$app" --exclude=out --exclude=main.c --exclude='*.o' --exclude='*.elf' \
    -cf - . | tar -C "$stage" -xf -

out="$app/out/$(basename "$app").pkg"
mkdir -p "$app/out"

"$packwright" --appimage-extract-and-run convert "$stage" --to pkg -o "$out" \
    --overwrite --drm free
"$packwright" --appimage-extract-and-run verify "$out"
"$packwright" --appimage-extract-and-run info "$out"

echo
echo "Built: $out"

#!/usr/bin/env bash
# Download the PS5 payload SDK and the Packwright CLI into this repo.
# Usage: ./scripts/bootstrap.sh
set -euo pipefail

here="$(cd "$(dirname "$0")" && pwd)"
root="$(dirname "$here")"

SDK_TAG="${SDK_TAG:-v0.50}"
PACKWRIGHT_TAG="${PACKWRIGHT_TAG:-v1.5.3}"

mkdir -p "$root/tools"

if [[ ! -d "$root/sdk/bin" ]]; then
    echo "Downloading ps5-payload-sdk $SDK_TAG..."
    curl -fL --retry 3 -o "$root/tools/ps5-payload-sdk.zip" \
        "https://github.com/ps5-payload-dev/sdk/releases/download/${SDK_TAG}/ps5-payload-sdk.zip"
    tmp="$(mktemp -d)"
    unzip -q "$root/tools/ps5-payload-sdk.zip" -d "$tmp"
    rm -rf "$root/sdk"
    mv "$tmp/ps5-payload-sdk" "$root/sdk"
    rm -rf "$tmp"
fi

if [[ ! -f "$root/tools/packwright.AppImage" ]]; then
    echo "Downloading Packwright $PACKWRIGHT_TAG..."
    curl -fL --retry 3 -o "$root/tools/packwright.AppImage" \
        "https://github.com/itsmemac/Packwright/releases/download/${PACKWRIGHT_TAG}/Packwright-${PACKWRIGHT_TAG}-linux-x64.AppImage"
    chmod +x "$root/tools/packwright.AppImage"
fi

echo "Done: sdk/ and tools/packwright.AppImage are ready."
echo "Docker image needed: silkeh/clang:18-bookworm (docker pull silkeh/clang:18-bookworm)"

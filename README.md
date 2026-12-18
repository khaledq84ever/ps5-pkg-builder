# PS5 PKG Builder

Build an installable **PS5 debug PKG (FPKG)** from a small homebrew app on Linux.

What it is:
- **SDK**: [ps5-payload-dev/sdk](https://github.com/ps5-payload-dev/sdk) v0.50 (in `sdk/`, from
  `tools/ps5-payload-sdk.zip`) — compiles PS5 ELFs and provides `make_fself.py` to fake-sign
  `eboot.bin`.
- **PKG packager**: [itsmemac/Packwright](https://github.com/itsmemac/Packwright) v1.5.3 CLI
  (`tools/packwright.AppImage`) — converts an app folder to a debug `.pkg` and verifies it.
- **Compiler container**: Docker image `silkeh/clang:18-bookworm` (clang-18, lld, make, python3).

Status: **verified on PC** — build → verify → info → extract round-trip passes. Not tested on a
real jailbroken PS5. Packwright's own note: "packages are experimental ... verified on this PC but
not tested on a console." A debug-enabled console (or a loader that accepts fake-signed eboots) is
expected to be required.

## Layout

```
ps5-pkg-builder/
  scripts/bootstrap.sh   downloads the SDK + Packwright CLI into sdk/ and tools/
  scripts/build-app.sh   main.c + sce_sys -> eboot.bin -> out/<app>.pkg (verified)
  scripts/build-pkg.sh   existing folder (eboot.bin + sce_sys) -> <out>.pkg (verified)
  examples/hello/        self-contained hello app (main.c, sce_sys/param.json, icon0.png)
  sdk/                   PS5 payload SDK (downloaded, gitignored)
  tools/                 packwright.AppImage, ps5-payload-sdk.zip (downloaded, gitignored)
```

## Setup

Binaries are not committed (the AppImage is 43 MB and the SDK is 35 MB). Fetch them first:

```bash
./scripts/bootstrap.sh                 # downloads SDK v0.50 + Packwright v1.5.3
# optional: native build instead of Docker
docker pull silkeh/clang:18-bookworm
```

## Usage

Build and package the example (or any app folder with the same layout):

```bash
./scripts/build-app.sh examples/hello
# -> examples/hello/eboot.bin
# -> examples/hello/out/hello.pkg  (verified debug PKG)
```

App folder requirements:

- `main.c` — freestanding PS5 source (raw syscalls via inline asm; no libc). See
  `examples/hello/main.c`. It supplies its own `_start` and `memset`.
- `sce_sys/param.json` — must include `titleId` (e.g. `PPSA99099`), `contentId` (36 chars,
  e.g. `UP9000-PPSA99099_00-PROSPERO00000000`), and `localizedParameters`.
- `sce_sys/icon0.png` — optional (Packwright converts it to `icon0.dds`).

Package an already-built folder (needs `eboot.bin` written by the SDK's `make_fself.py --ptype fake`):

```bash
./scripts/build-pkg.sh <folder> <out.pkg> --drm free
```

## Build details

1. `prospero-clang -c -ffreestanding main.c` against the SDK sysroot.
2. `prospero-lld --static -T sdk/samples/install_app/eboot.x` → static PS5 ELF.
3. `sdk/samples/install_app/make_fself.py --ptype fake --paid 0x3800000000000022
   --auth-info <SDK blob> --app-version 0x07590001 --fw-version 0x07590001 app.elf eboot.bin`
   → fake-signed `eboot.bin` (SELF).
4. `packwright convert <folder> --to pkg --drm free` → `\x7FFIH` debug PKG, then
   `packwright verify` and `packwright info` confirm the structure.

## Verified output (example)

```
Title       PS5 Hello
Title ID    PPSA99099
Content ID  UP9000-PPSA99099_00-PROSPERO00000000
Category    Game
Version     01.00
Format      Debug PKG
DRM         free
verify: Verified (structure, metadata and file decoding are intact)
```

`packwright info` reports "Missing Firmware" because `param.json` has no SDK/firmware field; it
does not fail verification.

## Caveats

- Only **debug packages** are produced (DRM-free / fake-signed). Retail packages need Sony keys.
- `--drm` is passed through to Packwright (`free`, `standard`, `upgradable`, `keep`).
- The Packwright CLI note about experimental PKG output applies; test on hardware before relying
  on it.
- `libprosperopkg` (LibProsperoPKG v2.5 native `.so`) was tried as an alternative and hung at 100%
  CPU during a build even on a 76 KB input; not used here.

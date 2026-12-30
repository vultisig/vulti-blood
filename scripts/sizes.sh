#!/bin/bash
# Sizes of the built libraries, in bytes. Markdown on stdout.
#
#   scripts/sizes.sh
#   VULTI_REPO=/path/to/vulti scripts/sizes.sh
#
# What it measures:
#   * every slice of bindings/ios/VultiFFI.xcframework (the static library
#     in it) and every bindings/android/jniLibs/<abi>/*.so of the Vulti
#     clone, as they lie there. Those are whatever was last built in that
#     clone, usually from a working branch: nothing records the commit, so
#     they are marked "unknown build" and are not the pin's sizes.
#   * this repo's target/release/libvb_harness.dylib when it is built: the
#     Rust reference behind the seam, at the pin.
#   * this repo's target/blood/libvb_*.dylib when they are built: each
#     ported module's Blood library behind the same seam, the one to set
#     beside the Rust reference. BLOOD_VERSION names the compiler when the
#     file is there.
#
# Stripped: the size after local symbols and debug info are removed, on a
# copy in a temporary folder (TMPDIR). Mach-O with strip -S -x; ELF with
# llvm-strip when one is found (the Android NDK's, rustup's llvm-tools or
# Homebrew's), otherwise "n/a". The originals are never written to.
#
# A static library's size is not what an app gains by linking it: the
# linker drops what is not called. Only a slice linked into the app says
# that (reports, "Open items").
set -eu

here="$(cd "$(dirname "$0")/.." && pwd)"
repo="${VULTI_REPO:-$here/../vulti}"
tmp="$(mktemp -d "${TMPDIR:-/tmp}/vb-sizes.XXXXXX")"
trap 'rm -rf "$tmp"' EXIT

size() { stat -f %z "$1" 2>/dev/null || stat -c %s "$1"; }
built() { date -r "$1" '+%Y-%m-%d %H:%M' 2>/dev/null || echo "?"; }

# An llvm-strip for ELF files, if this machine has one.
elf_strip=""
for c in \
  "$(command -v llvm-strip 2>/dev/null || true)" \
  "${ANDROID_NDK_HOME:-/nonexistent}"/toolchains/llvm/prebuilt/*/bin/llvm-strip \
  "${ANDROID_HOME:-$HOME/Library/Android/sdk}"/ndk/*/toolchains/llvm/prebuilt/*/bin/llvm-strip \
  "$(rustc --print sysroot 2>/dev/null || echo /nonexistent)"/lib/rustlib/*/bin/llvm-strip \
  /opt/homebrew/opt/llvm/bin/llvm-strip /usr/local/opt/llvm/bin/llvm-strip; do
  if [ -n "$c" ] && [ -x "$c" ]; then elf_strip="$c"; fi
done

# The stripped size of a copy, or "n/a".
stripped() {
  out="$tmp/$(basename "$1").stripped"
  rm -f "$out"
  case "$(file -b "$1")" in
    ELF*)
      [ -n "$elf_strip" ] && "$elf_strip" --strip-unneeded -o "$out" "$1" 2>/dev/null || true ;;
    *)
      strip -S -x -o "$out" "$1" 2>/dev/null || true ;;
  esac
  if [ -s "$out" ]; then size "$out"; else echo "n/a"; fi
  rm -f "$out"
}

archs() {
  case "$(file -b "$1")" in
    ELF*) file -b "$1" | sed -E 's/^ELF ([0-9]+-bit).*, (ARM aarch64|ARM|x86-64|Intel 80386).*/\2 \1/' ;;
    *) lipo -archs "$1" 2>/dev/null || echo "?" ;;
  esac
}

row() { # label, file, build
  echo "| $1 | $(archs "$2") | $(size "$2") | $(stripped "$2") | $3 |"
}

echo "| Library | CPU | Bytes | Stripped | Built from |"
echo "|---|---|---:|---:|---|"

found=0
if [ -d "$repo/bindings/ios/VultiFFI.xcframework" ]; then
  for f in "$repo"/bindings/ios/VultiFFI.xcframework/*/*.a; do
    [ -f "$f" ] || continue
    found=1
    row "\`VultiFFI.xcframework/$(basename "$(dirname "$f")")/$(basename "$f")\`" "$f" \
      "unknown build ($(built "$f"))"
  done
fi
if [ -d "$repo/bindings/android/jniLibs" ]; then
  for f in "$repo"/bindings/android/jniLibs/*/*.so; do
    [ -f "$f" ] || continue
    found=1
    row "\`jniLibs/$(basename "$(dirname "$f")")/$(basename "$f")\`" "$f" \
      "unknown build ($(built "$f"))"
  done
fi

ref="$here/target/release/libvb_harness.dylib"
if [ -f "$ref" ]; then
  pin="$(sed -n 's/.*vulti-core.*rev *= *"\([0-9a-f]\{7,40\}\)".*/\1/p' "$here/harness/usage/Cargo.toml" | head -1)"
  at="$(git -C "$here" rev-parse --short HEAD 2>/dev/null || echo "no commit yet")"
  [ -z "$(git -C "$here" status --porcelain 2>/dev/null)" ] || at="$at, uncommitted changes"
  row "\`libvb_harness.dylib\` (Rust reference behind the seam)" "$ref" \
    "pin \`$(echo "$pin" | cut -c1-12)\`, vulti-blood at $at ($(built "$ref"))"
else
  echo "| \`libvb_harness.dylib\` (Rust reference behind the seam) | | not built | | \`cargo build --release\` |"
fi

bv=""
[ -f "$here/BLOOD_VERSION" ] && bv="Blood $(head -1 "$here/BLOOD_VERSION"), "
bfound=0
for f in "$here"/target/blood/libvb_*.dylib "$here"/target/blood/libvb_*.so; do
  [ -f "$f" ] || continue
  bfound=1
  at="$(git -C "$here" rev-parse --short HEAD 2>/dev/null || echo "no commit yet")"
  [ -z "$(git -C "$here" status --porcelain 2>/dev/null)" ] || at="$at, uncommitted changes"
  row "\`$(basename "$f")\` (Blood, behind the seam)" "$f" \
    "${bv}vulti-blood at $at ($(built "$f"))"
done
[ "$bfound" = 1 ] ||
  echo "| \`libvb_usage.dylib\` (Blood, behind the seam) | | not built | | \`scripts/build-blood.sh\` |"

echo
[ "$found" = 1 ] || echo "No built bindings in \`$repo/bindings\`."
if [ -n "$elf_strip" ]; then
  echo "ELF stripped with \`$elf_strip\`."
else
  echo "No llvm-strip on this machine: the Android libraries' stripped sizes are n/a."
fi

#!/bin/sh
# first-page.sh TOOLKIT [main.m]     the first page a person sees is Blood's: main.m draws none, holds nobody at one, and has no lab's word. And it reads
# main.m, as check.sh does, for the simulator and for a phone (TestGroup.h, which wants Security, stands aside). TOOLKIT: pkg/ui of vultisig/blood.
set -eu
here=$(cd "$(dirname "$0")" && pwd); ui=${1:?pkg/ui of the toolkit}; m=${2:-$here/../main.m}; bad=0
no() { # WHAT PATTERN
    if grep -nE "$2" "$m" | cut -c1-140; grep -qE "$2" "$m"; then echo "first-page: main.m has $1" >&2; bad=$((bad + 1)); fi
}
no "a page of its own" 'UILabel|UIStackView|UIScrollView|UIImageView|drawRect|CAKeyframeAnimation|(filled|plain)ButtonConfiguration.*;.*title|welcome'
no "a step that a person has to pass first" 'NSUserDefaults|standardUserDefaults|AccessWelcome'
no "a lab's word" '@"[^"]*\b([Ll]ab|[Pp]review|[Tt]est vault)\b[^"]*"'
no "settings of AutoFill, which the app's own page has" 'ASSettingsHelper|ASCredentialIdentityStore'
d=$(mktemp -d "${TMPDIR:-/tmp}/first-page.XXXXXXXX"); trap 'rm -rf "$d"' EXIT
sed 's|^#import "../../mac/ui-shell/keys/TestGroup.h"$|static NSString *VBUpgradeGroup(NSString *home) { return home; }|' "$m" > "$d/main.m"
sed 's/^extern int32_t vulti_ios_bell/extern bool vulti_ios_storage_ready(const uint8_t *own_ptr, size_t own_len, const uint8_t *shared_ptr, size_t shared_len);\n&/' "$here/BloodApp.h" > "$d/BloodApp.h"
for t in arm64-apple-ios17.4-simulator arm64-apple-ios17.4; do
    if ${CLANG:-clang} -x objective-c -std=c23 -fobjc-arc -fblocks -ffreestanding -target $t -Wall -Wextra -Werror -Wno-incompatible-sysroot -DVB_DRIVE -nostdlibinc -ferror-limit=0 \
        -I"$d" -I"$here/stubs" -I"$here/.." -I"$ui/ios" -I"$ui/mac" -I"$ui" -fsyntax-only "$d/main.m" 2> "$d/said"; then echo "read: main.m for $t"
    else grep -E 'error' "$d/said" | sed "s|$d/||" | cut -c1-200; echo "first-page: main.m does not read for $t" >&2; bad=$((bad + 1)); fi
done
echo "first-page: faults=$bad"; [ "$bad" = 0 ]

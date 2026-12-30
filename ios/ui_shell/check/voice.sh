#!/bin/sh
# Build the UIKit action selector without an Apple SDK. The application's
# existing host stubs check declarations only. UIKit still needs a device.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
ui=${1:?the iOS toolkit pkg/ui folder}
d=$(mktemp -d "${2:-${TMPDIR:-/tmp}}/phone-voice.XXXXXXXX")
trap 'rm -rf "$d"' EXIT
cp -R "$here"/../voice/*.lproj "$d/"
python3 - "$here" "$d" <<'PY'
from pathlib import Path
import re,sys
root=Path(sys.argv[1]).parents[2]
d=Path(sys.argv[2])
words=(root/"blood/ui_app/core/words.blood").read_text()
decl=next(line for line in words.splitlines() if line.startswith("pub const LANGUAGES:"))
languages=set(re.findall(r'"([^"]+)"',decl))
assert languages and languages=={p.stem for p in d.glob("*.lproj")}
for lang in languages:
    value=(d/(lang+".lproj")/"Localizable.strings").read_text()
    assert re.fullmatch(r'"Show menu" = "[^"\n]+";\n',value),lang
print(len(languages),"localized menu actions")
PY
"${CLANG:-clang}" -x objective-c -std=c23 -fobjc-arc -fblocks -ffreestanding -target arm64-apple-ios17.4 \
    -Wall -Wextra -Werror -Wno-incompatible-sysroot -nostdlibinc \
    -I"$here/stubs" -I"$here" -I"$ui/ios" -I"$ui/mac" -I"$ui" \
    -c "$ui/ios/BloodView.m" -o "$d/host.o"
for selector in 'initWithName:target:selector:' 'showMenu:' 'setAccessibilityCustomActions:' 'Show menu'; do
    grep -aFq "$selector" "$d/host.o"
done
echo 'Unsigned iOS arm64 host includes the VoiceOver menu action'
# The pre-Paste toolkit has no edit menu. On newer hosts check the
# selectors on the same object as the VoiceOver action.
if grep -Fq 'UIEditMenuInteraction' "$ui/ios/BloodView.m"; then
    for selector in 'addInteraction:' 'configurationWithIdentifier:sourcePoint:' 'presentEditMenuWithConfiguration:' 'dismissMenu'; do
        grep -aFq "$selector" "$d/host.o" || { echo "Missing edit menu selector $selector" >&2; exit 1; }
    done
    echo 'Unsigned iOS arm64 host includes edit menu presentation and dismissal'
fi

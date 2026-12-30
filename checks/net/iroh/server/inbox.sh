#!/bin/bash
# Add only the Inbox display and retry records in the disposable app
# package. No name matching, pairing, vault or device services.
set -eu
root=$1
core="$root/blood/ui_app/core"
sed -n '
1,/^pub struct Tries {/p
/^pub struct Tries {/,/^}/ { /^pub struct Tries {/!p; }
/^pub fn Tries.note(/,/^}/p
/^pub fn Tries.keep(/p
/^pub fn Try.line(/,$p
' "$core/tries.blood" > app/tries.blood
sed -n '1,/^pub fn Words.with(/p' "$core/words.blood" > app/words.blood
cp "$core/os.blood" "$core/this_os.blood" app/
cp "$root/web-demo/page/words.pack" words.pack
grep -q '^pub fn hint(' app/tries.blood
grep -q '^pub fn Words.with(' app/words.blood
if grep -E 'app[.](pair|device|dates)[.]' app/{tries,words}.blood; then exit 1; fi

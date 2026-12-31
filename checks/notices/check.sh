#!/bin/sh
# check.sh        the notices name what is in the tree and what the apps are made from. Reads only; needs git.
#   1. every licence or notice file in the tree (not under reports/, verification/ or vectors/) is named in NOTICE
#      or in THIRD-PARTY-NOTICES.md by its path;
#   2. every origin in must-name.txt is named in THIRD-PARTY-NOTICES.md;
#   3. every licence that THIRD-PARTY-NOTICES.md says a part is under has its words there, or a link where the
#      licence itself allows a link (MPL-2.0);
#   4. the app's own page, blood/ui_app/core/components.blood, is what THIRD-PARTY-NOTICES.md says;
#   5. NOTICE sends the reader to THIRD-PARTY-NOTICES.md;
#   6. what makes the Apple bundles and the public web page puts them in (apple-store/carried.sh).
# It does not know what a build links: that is reports/production/store-rules.md, by reading the build scripts.
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$(git -C "$here" rev-parse --show-toplevel); cd "$root"
bad=0; say() { echo "notices: $*" >&2; bad=$((bad + 1)); }
tp=THIRD-PARTY-NOTICES.md
[ -f "$tp" ] || { say "no $tp"; : > "${TMPDIR:-/tmp}/empty.$$"; tp=${TMPDIR:-/tmp}/empty.$$; trap 'rm -f "$tp"' EXIT; }
n=0
for f in $(git ls-files | grep -E '(^|/)(LICEN[CS]ES?|COPYING|NOTICE|THIRD-PARTY[A-Z-]*)(\.[A-Za-z0-9]+)?$' | grep -vE '^(reports|verification|vectors)/' | grep -vxE 'LICENSE|NOTICE|THIRD-PARTY-NOTICES\.md'); do
    n=$((n + 1)); grep -qF "$f" NOTICE "$tp" || say "$f is in the tree and neither NOTICE nor THIRD-PARTY-NOTICES.md names it"
done
m=0
while IFS= read -r who; do
    case $who in ''|'#'*) continue;; esac
    m=$((m + 1)); grep -qF -- "$who" "$tp" || say "THIRD-PARTY-NOTICES.md does not name: $who"
done < "$here/must-name.txt"
t=0
for words in 'Permission is hereby granted, free of charge' 'Redistribution and use in source and binary forms' 'UNICODE LICENSE V3' \
    'Permission to use, copy, modify, distribute, and sell' 'provided that this notice is preserved' 'LLVM Exceptions' 'https://www.mozilla.org/MPL/2.0/' \
    'Apache License, Version 2.0'; do
    t=$((t + 1)); grep -qF -- "$words" "$tp" || say "THIRD-PARTY-NOTICES.md lacks a licence's words: $words"
done
python3 "$root/blood/ui_app/components.py" --check > /dev/null || say "the app's components page is stale"
grep -qF THIRD-PARTY-NOTICES.md NOTICE || say "NOTICE does not send the reader to THIRD-PARTY-NOTICES.md"
sh "$root/apple-store/carried.sh" --scripts > /dev/null || say "a build of Apple's or the web page leaves the notices or the privacy manifest out"
echo "notices: files=$n origins=$m texts=$t missing=$bad"
[ "$bad" -eq 0 ]

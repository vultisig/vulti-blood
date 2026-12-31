#!/bin/sh
# check.sh        the notices name what is in the tree and what the apps are made from. Reads only; needs git.
#   1. every licence or notice file in the tree (not under reports/, verification/ or vectors/) is named in NOTICE
#      or in THIRD-PARTY-NOTICES.md by its path;
#   2. every origin in must-name.txt is named in THIRD-PARTY-NOTICES.md;
#   3. every licence that THIRD-PARTY-NOTICES.md says a part is under has its words there, or a link where the
#      licence itself allows a link (MPL-2.0);
#   4. the app's own page, blood/ui_app/core/components.blood, is what THIRD-PARTY-NOTICES.md says;
#   5. parts.txt has a line for every row, and with BLOOD_SRC (a clone that has release/pins' two commits) for every file that Blood gives notice of;
#   6. NOTICE sends the reader to THIRD-PARTY-NOTICES.md.
# What a build links: linked.sh, which compiles the Mac, iPhone, watch and wasm programs; each of those builds asks parts.py too.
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
python3 -B "$here/parts.py" table > /dev/null || say "checks/notices/parts.txt and the notices do not agree"
pin() { sed -n "s/^$1=//p" release/pins; }
[ -z "${BLOOD_SRC:-}" ] || python3 -B "$here/parts.py" blood "$BLOOD_SRC" "$(pin BLOOD_UI)" "$(pin BLOOD_COMPILER)" > /dev/null || say "Blood gives notice of something that parts.txt does not know"
grep -qF THIRD-PARTY-NOTICES.md NOTICE || say "NOTICE does not send the reader to THIRD-PARTY-NOTICES.md"
echo "notices: files=$n origins=$m texts=$t missing=$bad"
[ "$bad" -eq 0 ]

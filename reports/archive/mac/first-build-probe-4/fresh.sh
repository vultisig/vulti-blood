#!/bin/zsh
# fresh.sh FROM TO: a clone of a test vault, taking the place of the last one of that name
S=/private/tmp/claude-501/s/599319929471/scratchpad/mac3/a4/vaults; [ -d "$S/$1" ] || exit 1; rm -rf "$S/$2"; cp -cR "$S/$1" "$S/$2"

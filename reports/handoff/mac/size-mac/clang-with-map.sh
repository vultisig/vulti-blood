#!/bin/zsh
# the usual clang; a link of a program also writes its map, $VB_MAP
for a in "$@"; do case "$a" in -c|-E|-S|-fsyntax-only|--version|-v|-dumpversion|-print*) exec /usr/bin/clang "$@";; esac; done
print -r -- "$@" >> $VB_MAP.args
exec /usr/bin/clang "$@" -Wl,-map,$VB_MAP

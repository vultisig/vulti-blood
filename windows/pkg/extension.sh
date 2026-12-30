#!/bin/sh
# Stage browser resources for an unpacked desktop build or its installer.
# The identity check expects a BrowserExtension folder within a bundle.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
tool=$here/../../mac/ui-shell/extension/own.py
src=${1:?extension source: blood/ext/browser} dest=${2:?destination}
if [ -e "$dest" ] || [ -L "$dest" ]; then echo "extension destination exists" >&2; exit 1; fi
tmp=$(mktemp -d "$(dirname "$dest")/.extension.XXXXXXXX")
trap 'rm -rf "$tmp"' EXIT
python3 "$tool" make "$src" "$tmp/BrowserExtension"
python3 "$tool" check "$tmp"
mv -T "$tmp/BrowserExtension" "$dest"

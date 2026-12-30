#!/bin/sh
set -eu
here=$(cd "$(dirname "$0")" && pwd)
root=${1:-${VULTI_ROOT:-"$here/../../.."}}
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
python3 "$here/test.py" "$root" "$work"
cd "$work"
blood check app
blood test app

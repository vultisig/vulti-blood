#!/bin/sh
# checks/brand.sh [FILE...]      every icon and logo a person can see is the released app's gold shield, and nothing of Vulti Blood's red look is left, or this fails.
# With no FILE: the list in checks/brand.py (what each platform's package takes its icon from), no image named like an icon may stand outside that list, and no source has
# a colour of the red look. With FILEs: those, as a packaging script gives them (an icon it staged, taken out of a package it made).
# The icons come from the released app: release/icons.py. checks/brand-broken.py: what this finds. For the fast gate: no compiler, no library, under a second.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
exec python3 -B "$here/brand.py" "$@"

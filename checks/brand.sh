#!/bin/sh
# checks/brand.sh [FILE...]      every icon and logo a person can see in a Vulti Blood build is the red shield, or this fails.
# With no FILE: the list in checks/brand.py (what each platform's package takes its icon from), and no image named like an icon may stand
# outside that list. With FILEs: those, as a packaging script gives them (an icon it staged, taken out of a package it made).
# A build under the released name has the released app's gold, and both sets are held here; checks/brand-broken.py: what each finds.
# The source of truth is mac/ui-shell/AppIcon.icon. For the fast gate: no compiler, no library, under a second.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
exec python3 -B "$here/brand.py" "$@"

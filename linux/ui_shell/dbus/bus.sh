#!/bin/sh
# The package's tests with a dbus-daemon of their own:   bus.sh WORKSPACE     (a folder with a workspace that has this folder as "dbus")
set -eu
cd "${1:?the workspace}"; conf=$(mktemp -d); trap 'kill $pid 2>/dev/null; rm -rf "$conf"' EXIT
dbus-daemon --session --nofork --address="unix:path=$conf/bus" & pid=$!
for _ in 1 2 3 4 5 6 7 8 9 10; do [ -S "$conf/bus" ] && break; sleep 0.2; done
# What the environment says is no part of what a verdict is remembered by.
DBUS_TEST=1 DBUS_SESSION_BUS_ADDRESS="unix:path=$conf/bus" BLOOD_NO_VERDICT_CACHE=1 blood test dbus --show-output

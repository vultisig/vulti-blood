#!/bin/sh
# Both .23 and .25 compile these startup diagnostics only into the fallback
# branches. They survive stripping. A static SDK has no dynamic imports to test.
set -eu
app=${1:?the Linux executable}
if LC_ALL=C grep -aFq \
    -e 'ui linux: built without Wayland/XCB/xkbcommon headers; native window host unavailable' \
    -e 'ui linux: built without the wgpu-native v29 renderer' -- "$app"; then
    echo "Cannot package $app: built without the Linux window host or wgpu-native renderer. Rebuild with the desktop SDK headers." >&2
    exit 1
else
    status=$?
    [ "$status" -eq 1 ] || exit "$status"
fi

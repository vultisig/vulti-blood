#!/bin/sh
# callers.sh [FOLDER]   every picture the app takes through pkg/image may be a secret (a key hidden in a photo, a scanned page, a frame with a code in it), so the app calls the
# marked functions alone (`image.png_encode_secret`), whose buffers are wiped. Red when its own code calls one without the mark. Tests and probes may.
set -eu
cd "${1:-$(dirname "$0")/../../..}"
bad=$(grep -rnE 'image\.(decode|decode_reduced|decode_into|decode_jpeg_into|decode_source|decode_source_into|resize|resize_with_cap|jpeg_decode_with|jpeg_encode|jpeg_encode_420|png_encode|png_encode_16)\(' --include='*.blood' blood/ui_app desktop windows linux ios mac android | grep -vE '^[^:]*(_tests?\.blood|/tests/)' || true)
n=$(grep -rnoE 'image\.[a-z_0-9]+_secret\(' --include='*.blood' blood/ui_app desktop windows linux ios mac android | wc -l)
[ -z "$bad" ] || { echo "FAIL a picture of the app is worked on without a wipe:"; echo "$bad"; exit 1; }
[ "$n" -ge 10 ] || { echo "FAIL only $n marked calls are found: this looks at the wrong place"; exit 1; }
echo "ok   $n calls, each marked secret"

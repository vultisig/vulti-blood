#!/bin/sh
# Exercise the Apple host's real frame key and pitch extraction without CoreText.
set -eu
src=${1:-${BLOOD_SRC:?path to a rebased Apple UI checkout}}/pkg/ui/mac/metal_mac.m
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
grep -q 'CGFloat line_h = pitch16 ? (CGFloat)pitch16 / 16.0' "$src"
{
cat <<'C'
#include <assert.h>
#include <stdbool.h>
#include <stdlib.h>
#include <stdint.h>
#include <string.h>
#define UI_RUN_BANDED 8u
#define UI_RUN_CLIP_INDEX 64u
#define CTFRAME_CACHE_SIZE 4u
typedef struct { float clip[4]; uint8_t align; } TextRun;
typedef void *CTFrameRef;
static void *CFRetain(void *f) { return f; }
#define CFRelease(f) ((void)(f))
#define mac_wiped_free(p, unused) free(p)
#define os_unfair_lock_lock(p) ((void)(p))
#define os_unfair_lock_unlock(p) ((void)(p))
C
sed -n '/^\/\/ Multiline CoreText frames,/,/^} CTFrameCacheEntry;/p' "$src"
echo 'typedef struct { int txb_frame_mu; CTFrameCacheEntry txb_frames[4]; uint64_t txb_frame_clock; } UiMetal;'
sed -n '/^static inline uint64_t fnv1a_bytes(/,/^}/p; /^static uint16_t txb_run_pitch16(/,/^}/p; /^static uint64_t txb_frame_hash(/,/^}/p; /^static CTFrameRef txb_frame_cache_lookup(/,/^}/p; /^static void txb_frame_cache_store(/,/^}/p' "$src"
cat <<'C'
int main(void) {
    UiMetal m = {0};
    TextRun r = {0};
    uint32_t packed = (240u << 19) | 0x8007ffffu;
    memcpy(&r.clip[1], &packed, 4);
    assert(txb_run_pitch16(&r) == 0);
    r.align = UI_RUN_CLIP_INDEX;
    assert(txb_run_pitch16(&r) == 0);
    r.align |= UI_RUN_BANDED;
    assert(txb_run_pitch16(&r) == 240);
    uint8_t text[] = "two lines";
    int frames[3];
    uint16_t pitches[] = {0, 240, 248};
    for (int i = 0; i < 3; ++i) {
        uint16_t p = pitches[i];
        assert(!txb_frame_cache_lookup(&m, text, 9, 192, 1, p, 300000, 48000));
        txb_frame_cache_store(&m, text, 9, 192, 1, p, 300000, 48000, &frames[i]);
    }
    for (int i = 0; i < 3; ++i)
        assert(txb_frame_cache_lookup(&m, text, 9, 192, 1, pitches[i], 300000, 48000) == &frames[i]);
    for (int i = 0; i < 4; ++i) free(m.txb_frames[i].text);
}
C
} > "$tmp/pitch.c"
for opt in 0 2; do
    "${CC:-cc}" -std=c11 -Wall -Wextra -Werror -O"$opt" "$tmp/pitch.c" -o "$tmp/pitch"
    "$tmp/pitch"
done
echo "Apple pitch and frame cache passed at O0 and O2"

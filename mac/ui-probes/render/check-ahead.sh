#!/bin/sh
# Type-checks the part of metal_mac.m that rasters glyphs, ahead of a frame and in it, without an SDK: its
# own lines as they are, Apple's functions as declared here. Usage: check-ahead.sh <blood checkout>
set -eu
src=${1:?blood checkout}; tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
m=$src/pkg/ui/mac/metal_mac.m
part() { awk -v a="$1" -v b="$2" 'index($0, a) == 1 && !n {on = 1} on {print; n++} on && index($0, b) == 1 {exit} END {if (!n) print "#error not found: " a}' "$m"; }
{
  cat <<'H'
#include <stdint.h>
#include <stdbool.h>
#include <stdatomic.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>
#include "glyph_ahead.h"
#define UI_METAL_TEST 1
__attribute__((objc_root_class)) @interface NSObject
+ (instancetype)new;
- (void)dealloc;
@end
typedef double CGFloat; typedef long CFIndex; typedef uint16_t CGGlyph, UniChar;
typedef struct { CGFloat x, y; } CGPoint; typedef struct { CGFloat width, height; } CGSize;
typedef struct { CGPoint origin; CGSize size; } CGRect; typedef struct { CGFloat a; } CGAffineTransform;
typedef const void *CFTypeRef; typedef struct CGContext *CGContextRef; typedef struct CGCs *CGColorSpaceRef; typedef const struct CTFont *CTFontRef;
extern const CGAffineTransform CGAffineTransformIdentity;
typedef uint32_t CGBitmapInfo; enum { kCGImageAlphaOnly = 7, kCGImageAlphaPremultipliedFirst = 2, kCGBitmapByteOrder32Little = 8192, kCTFontOrientationHorizontal = 1 };
CGPoint CGPointMake(CGFloat x, CGFloat y);
void CFRelease(CFTypeRef o); CFTypeRef CFRetain(CFTypeRef o);
CGColorSpaceRef CGColorSpaceCreateDeviceGray(void); void CGColorSpaceRelease(CGColorSpaceRef c);
extern const void *kCGColorSpaceSRGB; CGColorSpaceRef CGColorSpaceCreateWithName(const void *n);
CGContextRef CGBitmapContextCreate(void *d, size_t w, size_t h, size_t bpc, size_t bpr, CGColorSpaceRef s, CGBitmapInfo i);
void *CGBitmapContextGetData(CGContextRef c); size_t CGBitmapContextGetBytesPerRow(CGContextRef c);
void CGContextRelease(CGContextRef c); void CGContextSaveGState(CGContextRef c); void CGContextRestoreGState(CGContextRef c);
void CGContextSetAllowsAntialiasing(CGContextRef c, bool on); void CGContextSetShouldAntialias(CGContextRef c, bool on);
void CGContextSetAllowsFontSmoothing(CGContextRef c, bool on); void CGContextSetShouldSmoothFonts(CGContextRef c, bool on);
void CGContextSetShouldSubpixelPositionFonts(CGContextRef c, bool on); void CGContextSetAllowsFontSubpixelPositioning(CGContextRef c, bool on);
void CGContextSetAllowsFontSubpixelQuantization(CGContextRef c, bool on); void CGContextSetShouldSubpixelQuantizeFonts(CGContextRef c, bool on);
void CGContextSetTextMatrix(CGContextRef c, CGAffineTransform t);
void CGContextSetGrayFillColor(CGContextRef c, CGFloat g, CGFloat a); void CGContextSetRGBFillColor(CGContextRef c, CGFloat r, CGFloat g, CGFloat b, CGFloat a);
void CGContextTranslateCTM(CGContextRef c, CGFloat x, CGFloat y); void CGContextScaleCTM(CGContextRef c, CGFloat x, CGFloat y);
CGRect CTFontGetBoundingRectsForGlyphs(CTFontRef f, int o, const CGGlyph *g, CGRect *r, CFIndex n);
bool CTFontGetGlyphsForCharacters(CTFontRef f, const UniChar *c, CGGlyph *g, CFIndex n);
void CTFontDrawGlyphs(CTFontRef f, const CGGlyph *g, const CGPoint *p, size_t n, CGContextRef c); CGFloat CTFontGetSize(CTFontRef f);
typedef struct { uint32_t v; } os_unfair_lock;
#define OS_UNFAIR_LOCK_INIT ((os_unfair_lock){0})
void os_unfair_lock_lock(os_unfair_lock *l); void os_unfair_lock_unlock(os_unfair_lock *l);
typedef NSObject *dispatch_queue_t, *dispatch_queue_attr_t; typedef uint64_t dispatch_time_t;
#define DISPATCH_QUEUE_SERIAL ((dispatch_queue_attr_t)0)
#define DISPATCH_TIME_NOW 0ull
#define QOS_CLASS_UTILITY 0x11
#define NSEC_PER_MSEC 1000000ull
#define CLOCK_UPTIME_RAW 8
uint64_t clock_gettime_nsec_np(int c); int usleep(unsigned us);
dispatch_queue_t dispatch_queue_create(const char *n, dispatch_queue_attr_t a); dispatch_queue_attr_t dispatch_queue_attr_make_with_qos_class(dispatch_queue_attr_t a, int q, int r);
dispatch_time_t dispatch_time(dispatch_time_t t, int64_t d); void dispatch_after(dispatch_time_t t, dispatch_queue_t q, void (^b)(void));
#define MAX(a, b) ((a) > (b) ? (a) : (b))
#define MIN(a, b) ((a) < (b) ? (a) : (b))
@interface Tex : NSObject
@property(nonatomic, readonly) unsigned long height;
- (void)into:(const uint8_t *)p stride:(size_t)n;
@end
H
  grep -E '^#define (GLYPH_|LARGE_GLYPH|COLOR_GLYPH|ATLAS_|COLOR_ATLAS_)' "$m"
  part '// One persistent alpha-only context' '@end'
  awk '/^typedef struct/{b=""} {b=b $0 "\n"} /^} AtlasEntry;/{printf "%s", b; exit}' "$m"
  for t in GlyphBlit AtlasStrip AtlasPacker AtlasSlot; do awk -v t="} $t;" '/^typedef struct/{b=""} {b=b $0 "\n"} index($0, t) == 1 {printf "%s", b; exit}' "$m"; done
  cat <<'H'
typedef struct UiMetal {
    AtlasEntry glyph_map[GLYPH_HASH_SIZE]; Tex *atlas_tex, *color_atlas_tex; float scale; uint8_t ink_weight; bool font_smoothing, atlas_overflowed, glyph_map_has_entries; uint32_t atlas_size, color_atlas_size; AtlasPacker glyph_pack, color_pack;
    bool glyph_budget_short, glyph_budget_active; uint32_t glyph_raster_n; uint64_t glyph_raster_ns, glyph_rasters, txb_raster_grows, glyph_frame_seq, raster_scratch_fail_frame, color_raster_scratch_fail_frame, dedicated_alloc_fail_frame, large_glyph_last_frame[LARGE_GLYPH_CAP]; uint8_t large_glyph_spill_kind[LARGE_GLYPH_CAP];
    uint32_t test_raster_scratch_attempts, test_color_raster_scratch_attempts; bool test_fail_raster_scratch, test_fail_color_raster_scratch;
    uint32_t large_glyph_count; size_t large_glyph_bytes;
    CGContextRef txb_color_raster_ctx; uint8_t *txb_color_raster_buf; uint32_t txb_color_raster_w, txb_color_raster_h; CGColorSpaceRef txb_srgb_space;
    UiCoverage coverage; UiGlyphAhead *ahead; UiAheadPlan ahead_plan; UiAheadSet *ahead_sets[UI_AHEAD_SETS]; uint32_t ahead_set_n; bool ahead_on;
} UiMetal;
const AtlasEntry *glyph_fallback(UiMetal *m); uint64_t now_ns(const UiMetal *m); bool ensure_color_glyph_atlas(UiMetal *m); bool grow_glyph_atlas(UiMetal *m, bool is_color, uint32_t min_size); void note_atlas_overflow(UiMetal *m, uint8_t kind); CTFontRef font_for_id(UiMetal *m, uint32_t id);
uint32_t glyph_raster_min_per_frame(const UiMetal *m); uint64_t glyph_raster_budget_ns(const UiMetal *m);
H
  part '// Ensures the coverage context' '// Ensures the persistent sRGB'
  part 'static bool txb_ensure_color_raster_scratch' '}'
  part 'static inline bool glyph_row_has_ink' 'static const AtlasEntry *atlas_lookup_or_raster(' | sed '$d'
  part 'static inline uint32_t atlas_align_up' '}'
  part 'static bool atlas_rect_probe' '}'
  part 'static bool atlas_packer_probe' '}'
  part 'static uint32_t atlas_packer_min_size' '}'
  # The lookup down to where the atlas is written, which is Metal's.
  part 'static const AtlasEntry *atlas_lookup_or_raster(' '    size_t row_bytes = (size_t)gw * bpp;'
  cat <<'H'
    bytes = row_bytes; (void)ax; (void)ay; (void)texture; (void)raster_dt;
    [m->atlas_tex into:src stride:scratch_stride];
fallback:
    return glyph_fallback(m);
}
void use(UiMetal *m, CTFontRef f);
void use(UiMetal *m, CTFontRef f) { ahead_take(m); ahead_ask(m); ahead_forget(m); (void)atlas_lookup_or_raster(m, f, 1u, 1u, 1u, false); }
H
} > "$tmp/ahead.m"
${CC:-clang} -std=gnu2x -fobjc-runtime=macosx-15.0 -fobjc-arc -fblocks -fsyntax-only -Wall -Wextra -Werror -Wno-objc-root-class -Wno-incomplete-implementation -Wno-unused-function -I"$src/pkg/ui/mac" "$tmp/ahead.m" || { [ -z "${KEEP:-}" ] || cp "$tmp/ahead.m" "$KEEP"; exit 1; }
echo "metal_mac.m, glyphs in a frame and ahead of it: type-checks against the stubs"

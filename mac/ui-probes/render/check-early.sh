#!/bin/sh
# Type-checks the part of metal_mac.m that makes Metal's things on another thread, without an SDK: its own
# lines as they are, Apple's from ../system/stub-sdk. Usage: check-early.sh <blood checkout>
set -eu
src=${1:?blood checkout}; here=$(cd "$(dirname "$0")" && pwd); tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
m=$src/pkg/ui/mac/metal_mac.m
part() { awk -v a="$1" -v b="$2" 'index($0, a) == 1 {on = 1} on {print; n++} on && index($0, b) == 1 {exit} END {if (!n) print "#error not found: " a}' "$m"; }
{
  cat <<'H'
#include "MetalStub.h"
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#define TARGET_OS_OSX 1
#define TARGET_OS_IOS 0
#define START_STEP(s) ((void)(s))
#pragma clang assume_nonnull begin
@interface MTLCompileOptions : NSObject
@end
@interface NSObject (New)
+ (instancetype)new;
@end
id<MTLDevice> library_device(id<MTLLibrary> l);
typedef id dispatch_data_t, dispatch_group_t;
dispatch_group_t dispatch_group_create(void);
void dispatch_group_enter(dispatch_group_t g);
void dispatch_group_leave(dispatch_group_t g);
long dispatch_group_wait(dispatch_group_t g, dispatch_time_t t);
dispatch_queue_t dispatch_get_global_queue(long q, unsigned long f);
void dispatch_apply(size_t n, dispatch_queue_t _Nullable q, void (^b)(size_t i));
#define DISPATCH_APPLY_AUTO NULL
#define QOS_CLASS_USER_INTERACTIVE 0x21
dispatch_data_t _Nullable dispatch_data_create(const void *p, size_t n, _Nullable id q, dispatch_block_t _Nullable d);
#pragma clang assume_nonnull end
#ifndef DISPATCH_TIME_FOREVER
#define DISPATCH_TIME_FOREVER (~0ull)
#endif
typedef struct { unsigned base_t_count, ov_t_count, base_ic_count, ov_ic_count, base_s_count, ov_s_count, base_i_count, ov_i_count; bool has_mono_glyphs, has_color_glyphs; } UiLastFrame;
static const char ui_shaders_msl[4] = "abc";
static const unsigned char ui_metallib[4], ui_metallib_source_hash[33];
#define CC_SHA256_DIGEST_LENGTH 32
void CC_SHA256(const void *p, size_t n, unsigned char *out);
static id<MTLDevice> ui_default_device(void);
static void copy_shader_diag(const char *raw, char *dst, size_t cap);
static id<MTLLibrary> source_library(id<MTLDevice> dev, const char *msl_src, size_t len, char *err_buf, size_t err_cap);
void ui_metal_begin_early(void);
H
  echo 'typedef enum {'; part '    PIPE_QUAD, ' '} UiPipeline;'
  part 'typedef struct UiMetalPipelines {' '} UiMetalPipelines;'
  part 'typedef struct UiMetalEarly {' '} UiMetalEarly;'
  echo 'typedef struct { id<MTLDevice> device; id<MTLCommandQueue> queue; UiMetalPipelines pipelines; UiMetalEarly *early; pthread_mutex_t pso_mu; uint64_t shader_reload_gen; } UiMetal;'
  part 'static bool build_pipeline(' '}' | sed 's/p->library\.device/library_device(p->library)/'
  part 'static bool open_ui_pipelines(' '}'
  part 'static void early_free(' '}'
  part 'static void take_early_pipelines(' '}'
  part 'static bool frame_pipelines(' '}'
  part 'static UiMetalEarly *s_early;' '}'
  echo 'void take(UiMetal *m, bool headless) {'
  part '    if (!headless && s_early) {' '    if (!m->device) m->device'
  echo '}'
} > "$tmp/check.m"
cp "$tmp/check.m" "${KEEP:-/dev/null}" 2>/dev/null || true
${CC:-clang} -std=gnu2x -fobjc-runtime=macosx-15.0 -fobjc-arc -fblocks -fsyntax-only -Wall -Wextra -Werror \
  -Wno-objc-root-class -Wno-incomplete-implementation -Wno-nullability-completeness -Wno-undefined-internal -Wno-unused-function \
  -isystem "$here/../system/stub-sdk" "$tmp/check.m"
echo "metal_mac.m, Metal on another thread: type-checks against the stubs"

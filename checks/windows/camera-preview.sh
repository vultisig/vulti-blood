#!/bin/bash
# The production frame handoff against a fake capture and renderer. No camera or Windows session.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
t=$(mktemp -d)
trap 'rm -rf "$t"' EXIT
ulimit -c 0
cat >"$t/test.c" <<'C'
#include <assert.h>
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
typedef int LONG, SRWLOCK, HANDLE;
typedef int32_t HRESULT;
#define E_ACCESSDENIED ((HRESULT)0x80070005u)
#define MF_E_CAMERA_PRIVACY_NOT_ALLOWED ((HRESULT)0xC00DB798u)
#define MF_E_NO_CAPTURE_DEVICES_AVAILABLE ((HRESULT)0xC00DABE0u)
#define AcquireSRWLockExclusive(x) assert(++(*(x)) == 1)
#define ReleaseSRWLockExclusive(x) assert(--(*(x)) == 0)
#define AcquireSRWLockShared AcquireSRWLockExclusive
#define ReleaseSRWLockShared ReleaseSRWLockExclusive
#define InterlockedCompareExchange(p,a,b) (*(p))
#define InterlockedExchange(p,a) (*(p)=(a))
#define SecureZeroMemory(p,n) memset(p,0,n)
#define SetEvent(e) ((void)(e))
enum { SLOT = 7 };
static unsigned allocations, releases, uploads, clears;
static bool reject, fail_alloc;
static void *allocate(size_t n) {
    if (fail_alloc) return NULL;
    assert(n == 8);
    allocations++;
    return malloc(n);
}
static void release(void *p) {
    assert(p && !memcmp(p, (uint8_t[8]){0}, 8));
    releases++; free(p);
}
#define malloc allocate
#define free release
C
src="$here/../../windows/ui_shell/c/camera.c"
sed -n '/^enum { WANT_W/p; /^enum { RUNS = /p; /^static int32_t why(/,/^$/p' "$src" >>"$t/test.c"
sed -n '/^typedef struct {$/,/^} Eye;/p' "$src" >>"$t/test.c"
awk '/^static int32_t why/ { exit } body { print } /^static void let_go/ { body = 1 }' "$src" >>"$t/test.c"
cat >>"$t/test.c" <<'C'
static Eye *active;
static bool advance;
static uint8_t pixels[] = {3,2,1,0,6,5,4,0};
static uint64_t blood_ui_upload_external_pixels(uint64_t window, unsigned slot, uint8_t *b, size_t n, uint32_t w, uint32_t h, uint32_t row, unsigned order) {
    assert(!active->one && window == 9 && slot == 7 && w == 2 && h == 1 && row == 8 && n == 8 && order == 1);
    assert(!memcmp(b, (uint8_t[]){6,5,4,255,3,2,1,255}, 8));
    uploads++;
    if (advance) keep(active, pixels, 8, 2, 1);
    return !reject;
}
static void blood_ui_clear_external_texture(uint64_t window, unsigned slot) {
    assert(window == 9 && slot == 7);
    clears++;
}
C
sed -n '/^int32_t vk_view/,/^void vk_close/{ /^void vk_close/!p; }' "$src" >>"$t/test.c"
cat >>"$t/test.c" <<'C'
// Run the production read loop against source ticks and unusable samples.
// The fake clock advances only inside ReadSample, with no wall-clock sleeps.
typedef uint64_t ULONGLONG;
typedef int64_t LONGLONG;
typedef unsigned DWORD;
typedef int IMFSample;
enum { MF_SOURCE_READERF_ERROR = 1, MF_SOURCE_READERF_ENDOFSTREAM = 2,
       MF_SOURCE_READERF_CURRENTMEDIATYPECHANGED = 4, RUNNING = 0, E_FAIL = -1 };
#define SUCCEEDED(h) ((h) >= 0)
static uint64_t now;
static unsigned reads, samples, accepted;
static int sample;
typedef struct { unsigned ms; int kind; } Step;
enum { TICK, FRAME, INVALID };
static const Step *script;
static HRESULT read_sample(IMFSample **x) {
    assert(!samples);
    Step step = script[reads++];
    assert(step.ms && step.ms > now);
    now = step.ms;
    if (step.kind != TICK) { sample = step.kind; *x = &sample; samples++; }
    return RUNNING;
}
#define GetTickCount64() now
#define IMFSourceReader_ReadSample(r,stream,flags,at,f,when,x) ((void)(at),(void)(when),read_sample(x))
#define shape_of(r,sh) RUNNING
#define IMFSample_Release(x) samples--
#define take(e,x,sh) do { if (*(x) == FRAME) keep(e, pixels, 8, 2, 1); } while (0)
#define told(e,state) do { assert((state) == RUNS); accepted++; } while (0)
static void stream(const Step *steps, unsigned count, unsigned frames) {
    Eye eye = {0}, *e = &eye;
    HRESULT h = RUNNING;
    now = reads = samples = accepted = 0;
    script = steps;
C
sed -n '/^    for (ULONGLONG end = /,/^    if (e->seq .*lost(e);/p' "$src" >>"$t/test.c"
cat >>"$t/test.c" <<'C'
    assert(h == E_FAIL && reads == count && !samples && e->seq == frames);
    assert(!e->px && !e->one && allocations == releases);
    assert((accepted != 0) == (frames != 0) && stopped(e) == (frames != 0));
}
int main(void) {
    stream((Step[]){{5000,TICK},{5001,INVALID},{0}}, 2, 0);
    stream((Step[]){{1,FRAME},{5010,TICK},{0}}, 2, 1);
    stream((Step[]){{1,FRAME},{1001,INVALID},{5001,INVALID},{5002,INVALID},{0}}, 4, 1);
    // Recovery renews the deadline, even if the driver delivered the frame late.
    stream((Step[]){{1,FRAME},{4001,INVALID},{4999,FRAME},{7000,TICK},{9999,INVALID},{10000,TICK},{0}}, 6, 2);
    stream((Step[]){{1,FRAME},{8001,FRAME},{13000,TICK},{13010,TICK},{0}}, 4, 2);
    assert(why(E_ACCESSDENIED) == NOT_ALLOWED);
    assert(why(MF_E_CAMERA_PRIVACY_NOT_ALLOWED) == NOT_ALLOWED);
    assert(why(MF_E_NO_CAPTURE_DEVICES_AVAILABLE) == FAILED_);
    assert(why((HRESULT)0x80004005u) == FAILED_);
    for (unsigned i = 0; i < 4; ++i) {
        Eye eye = {0};
        active = &eye;
        uint64_t at = (uint64_t)(uintptr_t)&eye;
        unsigned start = uploads;
        uint32_t size[2];
        uint8_t photo[8];
        keep(active, pixels, 8, 2, 1);
        assert(vk_show(at) && uploads == start);
        assert(vk_view(at, 9));
        advance = true;
        assert(vk_show(at) && eye.shown == 1 && eye.seq == 2);
        advance = false;
        assert(vk_show(at) && vk_show(at) && uploads == start + 2 && eye.shown == 2);
        if (i == 2) {
            fail_alloc = true;
            keep(active, (uint8_t[12]){0}, 12, 3, 1);
        } else {
            keep(active, pixels, 8, 2, 1);
        }
        reject = i == 0;
        fail_alloc = i == 1;
        if (i < 3) {
            assert(!vk_show(at) && eye.shown == 2);
            reject = fail_alloc = false;
            keep(active, pixels, 8, 2, 1);  // capture already in flight
            assert(!vk_show(at) && !eye.px && !vk_shot(at, size, 2, photo, 8));
        } else {
            assert(vk_show(at) && eye.shown == 3);
            assert(vk_shot(at, size, 2, photo, 8) == 8);
            assert(!memcmp(photo, (uint8_t[]){1,2,3,255,4,5,6,255}, 8));
            lost(active);
        }
        vk_blank(9);
        assert(clears == i + 1 && !eye.one && allocations == releases);
    }
}
C
"${CC:-cc}" -std=c17 -Wall -Wextra -Werror -O2 "$t/test.c" -o "$t/test"
"$t/test"
echo "Windows camera preview handoff passed"

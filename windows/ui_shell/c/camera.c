// The camera, by Media Foundation: the calls of the released app (MfCamera.kt), on one thread of the camera's own. windows/ui_shell/camera_win.blood opens it, reads the
// codes in what it sees, and ends it; the window's thread shows its picture (`vk_show`). Every picture may hold a code: all are wiped.
#define WIN32_LEAN_AND_MEAN
#define COBJMACROS
#include <windows.h>
#include <mfapi.h>
#include <mferror.h>
#include <mfidl.h>
#include <mfreadwrite.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

// Taken when a camera is asked for: Windows N and Server have none of it, and a program that names it would not start there.
static struct { HRESULT (WINAPI *up)(ULONG, DWORD); HRESULT (WINAPI *down)(void); HRESULT (WINAPI *attributes)(IMFAttributes **, UINT32); HRESULT (WINAPI *type)(IMFMediaType **); HRESULT (WINAPI *stride)(DWORD, DWORD, LONG *);
    HRESULT (WINAPI *cameras)(IMFAttributes *, IMFActivate ***, UINT32 *); HRESULT (WINAPI *reader)(IMFMediaSource *, IMFAttributes *, IMFSourceReader **); } mf;
// The previous driver thread can still be shutting down on the next open.
// Publish the entry points once, holding one reference per system DLL.
static BOOL CALLBACK load_media(PINIT_ONCE once, PVOID param, PVOID *context) {
    (void)once; (void)param; (void)context;
    HMODULE p = LoadLibraryExW(L"mfplat.dll", NULL, LOAD_LIBRARY_SEARCH_SYSTEM32);
    HMODULE m = LoadLibraryExW(L"mf.dll", NULL, LOAD_LIBRARY_SEARCH_SYSTEM32);
    HMODULE r = LoadLibraryExW(L"mfreadwrite.dll", NULL, LOAD_LIBRARY_SEARCH_SYSTEM32);
#define NAME(at, from, what) (*(FARPROC *)&mf.at = GetProcAddress(from, what))
    if (p && m && r && NAME(up, p, "MFStartup") && NAME(down, p, "MFShutdown")
            && NAME(attributes, p, "MFCreateAttributes") && NAME(type, p, "MFCreateMediaType")
            && NAME(stride, p, "MFGetStrideForBitmapInfoHeader") && NAME(cameras, m, "MFEnumDeviceSources")
            && NAME(reader, r, "MFCreateSourceReaderFromMediaSource")) return TRUE;
#undef NAME
    memset(&mf, 0, sizeof(mf));
    if (r) FreeLibrary(r);
    if (m) FreeLibrary(m);
    if (p) FreeLibrary(p);
    return FALSE;
}
static bool named(void) {
    static INIT_ONCE once = INIT_ONCE_STATIC_INIT;
    return InitOnceExecuteOnce(&once, load_media, NULL, NULL) != FALSE;
}

enum { WANT_W = 1280, WANT_H = 720, MOST_MODES = 500, TRIES = 4, FRAME_MS = 5000, OPEN_MS = 15000, CLOSE_MS = 3000 };
enum { RUNS = 0, NOT_ALLOWED = 1, NONE = 2, FAILED_ = 3 };
typedef struct {
    LONG refs, stop; SRWLOCK one; HANDLE thread, opened, fresh, bell; int32_t went;
    uint8_t *px; size_t cap; uint32_t w, h; uint64_t seq, shown, looked; uint64_t window;   // `px`: rows from the top, blue first; guarded by `one`
    wchar_t test[600];
} Eye;
extern uint64_t blood_ui_upload_external_pixels(uint64_t host, uint64_t slot, const uint8_t *pixels, uint64_t n, uint64_t w, uint64_t h, uint64_t row, uint64_t order);   // the toolkit's
extern uint64_t blood_ui_clear_external_texture(uint64_t host, uint64_t slot);
extern uint64_t vp_pixels(const uint8_t *b, uint64_t n, uint64_t side); extern void vp_about(uint64_t at, uint64_t *out, uint64_t three); extern void vp_take(uint64_t at, uint8_t *out, uint64_t cap);   // pictures.c
enum { SLOT = 7 };   // app.host.CAMERA_SLOT

static void let_go(Eye *e) { if (InterlockedDecrement(&e->refs)) return; if (e->px) { SecureZeroMemory(e->px, e->cap); free(e->px); } CloseHandle(e->opened); CloseHandle(e->fresh); if (e->thread) CloseHandle(e->thread); free(e); }
static bool stopped(Eye *e) { return InterlockedCompareExchange(&e->stop, 0, 0) != 0; }
// `top`: the first row; each next one `pitch` bytes on, which may be backwards.
static void keep(Eye *e, const uint8_t *top, ptrdiff_t pitch, uint32_t w, uint32_t h) {
    size_t n = (size_t)w * h * 4u; AcquireSRWLockExclusive(&e->one);
    // The window may have retired this stream during ReadSample.
    if (stopped(e)) { ReleaseSRWLockExclusive(&e->one); return; }
    if (n > e->cap) { if (e->px) { SecureZeroMemory(e->px, e->cap); free(e->px); } e->px = malloc(n); e->cap = e->px ? n : 0; }
    if (e->px) { for (uint32_t y = 0; y < h; y++) memcpy(e->px + (size_t)y * w * 4u, top + (ptrdiff_t)y * pitch, (size_t)w * 4u); for (size_t i = 3; i < n; i += 4) e->px[i] = 255; e->w = w; e->h = h; e->seq++; }
    ReleaseSRWLockExclusive(&e->one); SetEvent(e->fresh); if (e->bell) SetEvent(e->bell);
}
// A dead stream has no last photo. Drop it before driver shutdown can block.
static void lost(Eye *e) {
    AcquireSRWLockExclusive(&e->one);
    InterlockedExchange(&e->stop, 1);
    if (e->px) { SecureZeroMemory(e->px, e->cap); free(e->px); e->px = NULL; }
    e->cap = e->w = e->h = 0;
    ReleaseSRWLockExclusive(&e->one);
    SetEvent(e->fresh);
    if (e->bell) SetEvent(e->bell);
}
static int32_t why(HRESULT h) {
    // The Frame Server reports Privacy Settings denial separately.
    return h == E_ACCESSDENIED || h == MF_E_CAMERA_PRIVACY_NOT_ALLOWED ? NOT_ALLOWED : FAILED_;
}

typedef struct { DWORD i; uint32_t w, h; bool slow; } Mode;
// 15 pictures a second before fewer; then the smallest that is large enough; then the largest below; then the camera's own order.
static int before(const void *a, const void *b) {
    const Mode *x = a, *y = b; bool xl = x->w >= WANT_W && x->h >= WANT_H, yl = y->w >= WANT_W && y->h >= WANT_H; int64_t xa = (int64_t)x->w * x->h, ya = (int64_t)y->w * y->h;
    if (x->slow != y->slow) return x->slow ? 1 : -1; if (xl != yl) return xl ? -1 : 1; if (xa != ya) return (xa < ya) == xl ? -1 : 1; return x->i < y->i ? -1 : 1;
}
static HRESULT as_rgb(IMFSourceReader *r) {
    IMFMediaType *t = NULL; HRESULT h = mf.type(&t); if (FAILED(h)) return h;
    h = IMFMediaType_SetGUID(t, &MF_MT_MAJOR_TYPE, &MFMediaType_Video); if (SUCCEEDED(h)) h = IMFMediaType_SetGUID(t, &MF_MT_SUBTYPE, &MFVideoFormat_RGB32); if (SUCCEEDED(h)) h = IMFSourceReader_SetCurrentMediaType(r, (DWORD)MF_SOURCE_READER_FIRST_VIDEO_STREAM, NULL, t);
    IMFMediaType_Release(t); return h;
}
static HRESULT choose(IMFSourceReader *r) {
    Mode *m = calloc(MOST_MODES, sizeof(*m)); int n = 0; if (!m) return E_OUTOFMEMORY;
    for (DWORD i = 0; i < MOST_MODES; i++) {
        IMFMediaType *t = NULL; if (FAILED(IMFSourceReader_GetNativeMediaType(r, (DWORD)MF_SOURCE_READER_FIRST_VIDEO_STREAM, i, &t))) break;
        UINT64 size = 0, rate = 0; IMFMediaType_GetUINT64(t, &MF_MT_FRAME_SIZE, &size); IMFMediaType_GetUINT64(t, &MF_MT_FRAME_RATE, &rate); IMFMediaType_Release(t);
        uint32_t w = (uint32_t)(size >> 32), h = (uint32_t)size, a = (uint32_t)(rate >> 32), b = (uint32_t)rate; if (w && h) m[n++] = (Mode){ i, w, h, b && a && a < 15ull * b };
    }
    qsort(m, (size_t)n, sizeof(*m), before); HRESULT h = E_FAIL;
    for (int k = 0; k < n && k < TRIES && FAILED(h); k++) { IMFMediaType *t = NULL; if (FAILED(IMFSourceReader_GetNativeMediaType(r, (DWORD)MF_SOURCE_READER_FIRST_VIDEO_STREAM, m[k].i, &t))) continue; h = IMFSourceReader_SetCurrentMediaType(r, (DWORD)MF_SOURCE_READER_FIRST_VIDEO_STREAM, NULL, t); IMFMediaType_Release(t); if (SUCCEEDED(h)) h = as_rgb(r); }
    free(m); return SUCCEEDED(h) ? h : as_rgb(r);
}
typedef struct { uint32_t w, h; LONG stride; } Shape;
static HRESULT shape_of(IMFSourceReader *r, Shape *s) {
    IMFMediaType *t = NULL; HRESULT h = IMFSourceReader_GetCurrentMediaType(r, (DWORD)MF_SOURCE_READER_FIRST_VIDEO_STREAM, &t); if (FAILED(h)) return h;
    UINT64 size = 0; h = IMFMediaType_GetUINT64(t, &MF_MT_FRAME_SIZE, &size); s->w = (uint32_t)(size >> 32); s->h = (uint32_t)size; if (SUCCEEDED(h) && (!s->w || !s->h || s->w > 8192 || s->h > 8192)) h = MF_E_INVALIDMEDIATYPE;
    UINT32 k = 0; if (SUCCEEDED(IMFMediaType_GetUINT32(t, &MF_MT_DEFAULT_STRIDE, &k))) s->stride = (LONG)k; else if (FAILED(mf.stride(22, s->w, &s->stride))) s->stride = (LONG)(4u * s->w);   // 22: D3DFMT_X8R8G8B8
    IMFMediaType_Release(t); return h;
}
static void take(Eye *e, IMFSample *sample, const Shape *s) {
    IMFMediaBuffer *b = NULL; IMF2DBuffer *two = NULL; BYTE *p = NULL; LONG pitch = 0; DWORD most = 0, n = 0; if (FAILED(IMFSample_ConvertToContiguousBuffer(sample, &b))) return;
    if (SUCCEEDED(IMFMediaBuffer_QueryInterface(b, &IID_IMF2DBuffer, (void **)&two))) {
        if (SUCCEEDED(IMF2DBuffer_Lock2D(two, &p, &pitch))) { if ((uint32_t)labs(pitch) >= s->w * 4u) keep(e, p, pitch, s->w, s->h); IMF2DBuffer_Unlock2D(two); } IMF2DBuffer_Release(two);
    } else if (SUCCEEDED(IMFMediaBuffer_Lock(b, &p, &most, &n))) {
        size_t row = (size_t)labs(s->stride); if (row >= s->w * 4u && (uint64_t)row * s->h <= n) keep(e, s->stride < 0 ? p + row * (s->h - 1u) : p, s->stride, s->w, s->h); IMFMediaBuffer_Unlock(b);
    }
    IMFMediaBuffer_Release(b);
}
static HRESULT source_of(IMFMediaSource **out) {
    IMFAttributes *a = NULL; IMFActivate **all = NULL; UINT32 n = 0; HRESULT h = mf.attributes(&a, 1); if (SUCCEEDED(h)) h = IMFAttributes_SetGUID(a, &MF_DEVSOURCE_ATTRIBUTE_SOURCE_TYPE, &MF_DEVSOURCE_ATTRIBUTE_SOURCE_TYPE_VIDCAP_GUID);
    if (SUCCEEDED(h)) h = mf.cameras(a, &all, &n); if (SUCCEEDED(h)) h = n ? IMFActivate_ActivateObject(all[0], &IID_IMFMediaSource, (void **)out) : MF_E_NO_CAPTURE_DEVICES_AVAILABLE;
    for (UINT32 i = 0; i < n; i++) IMFActivate_Release(all[i]); CoTaskMemFree(all); if (a) IMFAttributes_Release(a); return h;
}
static HRESULT reader_of(IMFMediaSource *s, IMFSourceReader **r) {
    IMFAttributes *a = NULL; HRESULT h = mf.attributes(&a, 1); if (SUCCEEDED(h)) h = IMFAttributes_SetUINT32(a, &MF_SOURCE_READER_ENABLE_VIDEO_PROCESSING, 1); if (SUCCEEDED(h)) h = mf.reader(s, a, r); if (a) IMFAttributes_Release(a);
    if (SUCCEEDED(h)) { IMFSourceReader_SetStreamSelection(*r, (DWORD)MF_SOURCE_READER_ALL_STREAMS, FALSE); h = IMFSourceReader_SetStreamSelection(*r, (DWORD)MF_SOURCE_READER_FIRST_VIDEO_STREAM, TRUE); }
    return h;
}
static void told(Eye *e, int32_t went) { if (WaitForSingleObject(e->opened, 0)) { e->went = went; SetEvent(e->opened); } }
// It runs once its first picture is there: a camera that is busy, or shut off, shows itself so.
static void real(Eye *e) {
    IMFMediaSource *s = NULL; IMFSourceReader *r = NULL; Shape sh = { 0 }; if (!named()) { told(e, NONE); return; } HRESULT h = mf.up(MF_VERSION, MFSTARTUP_LITE); bool up = SUCCEEDED(h);
    if (up) h = source_of(&s); if (h == (HRESULT)MF_E_NO_CAPTURE_DEVICES_AVAILABLE) { told(e, NONE); goto out; }
    if (SUCCEEDED(h)) h = reader_of(s, &r); if (SUCCEEDED(h)) h = choose(r); if (SUCCEEDED(h)) h = shape_of(r, &sh);
    // Source ticks and unusable samples must not keep a stale photo alive.
    // This deadline can only be checked when the synchronous driver call returns.
    for (ULONGLONG end = GetTickCount64() + FRAME_MS; SUCCEEDED(h) && !stopped(e);) {
        DWORD at = 0, f = 0; LONGLONG when = 0; IMFSample *x = NULL; h = IMFSourceReader_ReadSample(r, (DWORD)MF_SOURCE_READER_FIRST_VIDEO_STREAM, 0, &at, &f, &when, &x);
        if (SUCCEEDED(h) && (f & (MF_SOURCE_READERF_ERROR | MF_SOURCE_READERF_ENDOFSTREAM))) h = E_FAIL;
        if (SUCCEEDED(h) && (f & MF_SOURCE_READERF_CURRENTMEDIATYPECHANGED)) h = shape_of(r, &sh);
        uint64_t before = e->seq;
        if (SUCCEEDED(h) && x) take(e, x, &sh);
        if (x) IMFSample_Release(x);
        if (e->seq != before) {
            end = GetTickCount64() + FRAME_MS;
            if (!before) told(e, RUNS);
        } else if (SUCCEEDED(h) && GetTickCount64() > end) h = E_FAIL;
    }
    if (e->seq && !stopped(e)) lost(e);
    told(e, why(h));
out:
    if (r) IMFSourceReader_Release(r); if (s) { IMFMediaSource_Shutdown(s); IMFMediaSource_Release(s); } if (up) mf.down();
}
#ifndef VB_RELEASE
// STAND-IN for a machine without a camera, with VULTI_TEST_KEYS=1 alone: the picture VULTI_TEST_CAMERA, again and again. A release build
// (-DVB_RELEASE, windows/pkg/toolchain/cc.sh) has neither this nor the variables' names.
static void played(Eye *e) {
    HANDLE f = CreateFileW(e->test, GENERIC_READ, FILE_SHARE_READ, NULL, OPEN_EXISTING, 0, NULL); DWORD n = f == INVALID_HANDLE_VALUE ? 0 : GetFileSize(f, NULL), k = 0; uint8_t *b = n && n < 1u << 26 ? malloc(n) : NULL; uint64_t p = b && ReadFile(f, b, n, &k, NULL) && k == n ? vp_pixels(b, n, 1280) : 0, a[3] = { 0 };
    if (f != INVALID_HANDLE_VALUE) CloseHandle(f); free(b); if (!p) { told(e, NONE); return; }
    vp_about(p, a, 3); uint8_t *px = calloc(1, (size_t)a[0]); if (px) { vp_take(p, px, a[0]); for (uint64_t i = 0; i < a[0]; i += 4) { uint8_t c = px[i]; px[i] = px[i + 2]; px[i + 2] = c; } }
    while (px && !stopped(e)) { keep(e, px, (ptrdiff_t)a[1] * 4, (uint32_t)a[1], (uint32_t)a[2]); told(e, RUNS); Sleep(66); } told(e, FAILED_); if (px) SecureZeroMemory(px, (size_t)a[0]); free(px);
}
#endif
static DWORD WINAPI runs(void *at) {
    Eye *e = at; HRESULT com = CoInitializeEx(NULL, COINIT_MULTITHREADED);
#ifndef VB_RELEASE
    if (*e->test) played(e); else
#endif
    real(e);
    if (SUCCEEDED(com)) CoUninitialize(); let_go(e); return 0; }

// A running camera, or 0 with `*went`: 1 not allowed, 2 there is none, 3 anything else. Waits for its first picture. `bell` rings for each picture.
uint64_t vk_open(int32_t bell, int32_t *went, uint64_t one) {
    if (one != 1) return 0; *went = FAILED_; Eye *e = calloc(1, sizeof(*e)); if (!e) return 0; InitializeSRWLock(&e->one);
#ifndef VB_RELEASE
    wchar_t yes[4];
    if (GetEnvironmentVariableW(L"VULTI_TEST_KEYS", yes, 4) != 1 || *yes != L'1' || GetEnvironmentVariableW(L"VULTI_TEST_CAMERA", e->test, 600) >= 600) *e->test = 0;
#endif
    e->refs = 2; e->went = FAILED_; e->bell = (HANDLE)(intptr_t)bell; if (bell == -1) e->bell = NULL; e->opened = CreateEventW(NULL, TRUE, FALSE, NULL); e->fresh = CreateEventW(NULL, FALSE, FALSE, NULL);
    HANDLE t = e->opened && e->fresh ? CreateThread(NULL, 0, runs, e, 0, NULL) : NULL; if (!t) { let_go(e); let_go(e); return 0; } e->thread = t;
    if (!WaitForSingleObject(e->opened, OPEN_MS)) *went = e->went; if (*went == RUNS) return (uint64_t)(uintptr_t)e;
    InterlockedExchange(&e->stop, 1); let_go(e); return 0;
}
// The next picture that was not looked at yet, red first, after at most `ms`: its size in `out`, or 0. With no room it is only said how much is needed.
int64_t vk_look(uint64_t at, uint32_t ms, uint32_t *size, uint64_t two, uint8_t *out, uint64_t cap) {
    Eye *e = (Eye *)(uintptr_t)at; if (two != 2) return 0;
    AcquireSRWLockShared(&e->one);
    bool wait = e->looked == e->seq;
    ReleaseSRWLockShared(&e->one);
    if (wait) WaitForSingleObject(e->fresh, ms);
    int64_t r = 0; AcquireSRWLockExclusive(&e->one);
    if (e->px && e->looked != e->seq) {
        uint64_t n = (uint64_t)e->w * e->h * 4u; r = (int64_t)n; size[0] = e->w; size[1] = e->h;
        if (cap >= n) { for (uint64_t i = 0; i < n; i += 4) { out[i] = e->px[i + 2]; out[i + 1] = e->px[i + 1]; out[i + 2] = e->px[i]; out[i + 3] = 255; } e->looked = e->seq; }
    }
    ReleaseSRWLockExclusive(&e->one); return r;
}
// The window's thread: its picture is to be in that window, or (0) in none any more.
int32_t vk_view(uint64_t at, uint64_t window) { Eye *e = (Eye *)(uintptr_t)at; e->window = window; e->shown = 0; return window != 0; }
void vk_blank(uint64_t window) { if (window) blood_ui_clear_external_texture(window, SLOT); }
// The window's thread, in each turn: the newest picture, as in a mirror.
int32_t vk_show(uint64_t at) {
    Eye *e = (Eye *)(uintptr_t)at;
    if (!e->window) return !stopped(e);
    AcquireSRWLockShared(&e->one);
    if (stopped(e)) { ReleaseSRWLockShared(&e->one); return 0; }
    // A failed resize can leave no storage for a previously live frame.
    if (e->shown == e->seq && (e->px || !e->seq)) { ReleaseSRWLockShared(&e->one); return 1; }
    uint64_t seq = e->seq;
    uint32_t w = e->w, h = e->h;
    size_t n = (size_t)w * h * 4u;
    uint8_t *b = e->px ? malloc(n) : NULL;
    if (b) {
        const uint32_t *s = (const uint32_t *)e->px;
        uint32_t *d = (uint32_t *)b;
        for (uint32_t y = 0; y < h; y++, s += w, d += w)
            for (uint32_t x = 0; x < w; x++) d[x] = s[w - 1u - x];
    }
    ReleaseSRWLockShared(&e->one);
    if (!b) { lost(e); return 0; }
    bool shown = blood_ui_upload_external_pixels(e->window, SLOT, b, n, w, h, w * 4u, 1) == 1; // blue first
    SecureZeroMemory(b, n);
    free(b);
    // A frozen preview must not leave the shutter or scanner active.
    if (!shown) { lost(e); return 0; }
    if (stopped(e)) return 0;
    e->shown = seq;
    return 1;
}
// The shutter borrows the latest unmirrored picture, independently of the
// reader's sequence. Blood supplies the memory and encodes the PNG.
uint64_t vk_shot(uint64_t at, uint32_t *size, uint64_t two, uint8_t *out, uint64_t cap) {
    Eye *e = (Eye *)(uintptr_t)at;
    if (!e || two != 2) return 0;
    AcquireSRWLockShared(&e->one);
    uint64_t n = e->px ? (uint64_t)e->w * e->h * 4u : 0;
    size[0] = e->w; size[1] = e->h;
    if (cap == n) {
        for (uint64_t i = 0; i < n; i += 4) {
            out[i] = e->px[i + 2]; out[i + 1] = e->px[i + 1];
            out[i + 2] = e->px[i]; out[i + 3] = 255;
        }
    }
    ReleaseSRWLockShared(&e->one);
    return n;
}
// Ends it. Waits, but not for ever: a camera that hangs in its driver keeps its thread and what that needs, and is let go there.
void vk_close(uint64_t at) { Eye *e = (Eye *)(uintptr_t)at; InterlockedExchange(&e->stop, 1); WaitForSingleObject(e->thread, CLOSE_MS); let_go(e); }

// The C of the Windows app that reads what comes from outside, under libFuzzer and AddressSanitizer on a real Windows (fuzz.sh). Built three times:
//   PICTURE    a file the person drops, or one from another device: c/pictures.c over Windows' own decoders
//   PDF_PAGE     the same for a page of a PDF, over Windows.Data.Pdf
//   DOOR      what a program sends to the helpers' socket: c/door.c, its frames in pieces, with connections that end anywhere
// Windows' decoders are not built for this: what they do with a picture counts only when it ends the program or writes where ASan looks.
#define WIN32_LEAN_AND_MEAN
#define COBJMACROS
#define CINTERFACE
#include <winsock2.h>
#include <afunix.h>
#include <windows.h>
#include <stdio.h>
#ifdef DOOR
#include "door.c"
enum { MOST = 4096 };
static char g_path[MAX_PATH]; static volatile LONG g_ended; static LONG g_heard;
// The app's side: everyone may come in, each frame is taken and answered, one in seven is refused the next.
static DWORD WINAPI app(LPVOID x) {
    (void)x; uint32_t o[4]; int32_t k; static uint8_t b[MOST + 4];
    while ((k = vd_next(o, 4))) {
        if (k == CAME) { vd_let(o[0], o[0] % 11 != 0); continue; }
        int64_t n = vd_take(o[0], b + 4, MOST); if (n < 0) continue; g_heard++; uint32_t m = (uint32_t)n; memcpy(b, &m, 4);
        if (n && b[4] % 7 == 0) vd_let(o[0], 0); else vd_answer(o[0], b, (uint64_t)n + 4);
    }
    InterlockedExchange(&g_ended, 1); return 0;
}
static void begin(void) {
    char t[MAX_PATH]; GetTempPathA(MAX_PATH, t); snprintf(g_path, sizeof g_path, "%svf%lu", t, GetCurrentProcessId());
    if (vd_begin(MOST) || vd_open((uint8_t *)g_path, strlen(g_path)) != 1) { puts("no door"); ExitProcess(3); } CloseHandle(CreateThread(NULL, 0, app, NULL, 0, NULL));
}
// A piece begins with a byte: how long it is, and what is done after it (an answer is read, or the connection ends).
int LLVMFuzzerTestOneInput(const uint8_t *b, size_t n) {
    static bool on; if (!on) { on = true; begin(); } struct sockaddr_un a; address((uint8_t *)g_path, strlen(g_path), &a);
    SOCKET s = socket(AF_UNIX, SOCK_STREAM, 0); if (s == INVALID_SOCKET) return 0; if (connect(s, (struct sockaddr *)&a, sizeof a)) { closesocket(s); return 0; }
    char r[MOST + 4];
    for (size_t i = 0; i < n;) { uint8_t h = b[i++]; size_t k = h & 63; k = k > n - i ? n - i : k; if (k && send(s, (const char *)b + i, (int)k, 0) <= 0) break; i += k; if (h >> 6 == 1) { fd_set q; FD_ZERO(&q); FD_SET(s, &q); struct timeval t = { 0, 2000 }; if (select(0, &q, NULL, NULL, &t) > 0) recv(s, r, sizeof r, 0); }
        // (Not by SO_RCVTIMEO, which is half a second at least.)
        if (h >> 6 == 3 && (h & 1)) break; }
    shutdown(s, SD_SEND); closesocket(s); return 0;
}
#else
#include "pictures.c"
static void taken(uint64_t at, uint64_t side) {
    if (!at) return; uint64_t o[3]; vp_about(at, o, 3); if (o[0] != o[1] * o[2] * 4 || o[1] > side || o[2] > side || !o[1] || !o[2]) { printf("%llu bytes for %llu x %llu\n", o[0], o[1], o[2]); abort(); }
    uint8_t *b = malloc(o[0]); vp_take(at, b, b ? o[0] : 0); if (b) for (uint64_t i = 3; i < o[0]; i += 4) if (b[i] != 255) { puts("not on white"); abort(); } free(b);
}
int LLVMFuzzerTestOneInput(const uint8_t *b, size_t n) {
    static bool on; if (!on) { on = true; RoInitialize(RO_INIT_MULTITHREADED); } if (!n) return 0;
#ifdef PDF_PAGE
    uint32_t count = 0; taken(vp_page_at(b + 1, n - 1, 64, b[0] & 3, &count, 1), 64);
#else
    uint64_t longest = vp_longest(b + 1, n - 1), side = 1 + b[0] * 4u, at = vp_pixels(b + 1, n - 1, side); if (at && !longest) { puts("a picture of no size"); abort(); } taken(at, side);
#endif
    return 0;
}
#endif

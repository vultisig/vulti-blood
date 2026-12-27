// A helper's line to the app on Windows: AF_UNIX by Winsock, for ../helpers/place.blood. Whole messages, waiting. SECRET: they stay the caller's to wipe.
#define WIN32_LEAN_AND_MEAN
#include <winsock2.h>
#include <afunix.h>
#include <windows.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
int64_t vl_dial(const uint8_t *path, uint64_t n) {
    static int on; WSADATA d; struct sockaddr_un a = { AF_UNIX, { 0 } }; if (!n || n >= sizeof(a.sun_path) || (!on && WSAStartup(0x0202, &d))) return -1;
    on = 1; memcpy(a.sun_path, path, n); SOCKET s = WSASocketW(AF_UNIX, SOCK_STREAM, 0, NULL, 0, WSA_FLAG_OVERLAPPED | WSA_FLAG_NO_HANDLE_INHERIT); if (s == INVALID_SOCKET) return -1;
    if (connect(s, (struct sockaddr *)&a, sizeof(a))) { closesocket(s); return -1; }
    return (int64_t)s;
}
static int32_t all(int64_t line, char *p, uint64_t n, int out) {
    while (n) { int m = n > 1 << 20 ? 1 << 20 : (int)n, k = out ? send((SOCKET)line, p, m, 0) : recv((SOCKET)line, p, m, 0); if (k <= 0) return 0; p += k; n -= (uint64_t)k; }
    return 1;
}
int32_t vl_send(int64_t line, const uint8_t *b, uint64_t n) { return all(line, (char *)b, n, 1); }
int32_t vl_read(int64_t line, uint8_t *b, uint64_t n) { return all(line, (char *)b, n, 0); }
void vl_close(int64_t line) { shutdown((SOCKET)line, SD_BOTH); closesocket((SOCKET)line); }
// Browsers put a native host in a job that ends with it: the app leaves that job where it may (Mozilla's and Chrome's own advice).
int32_t vl_start(const uint8_t *path, uint64_t n) {
    int k = n && n < 4096 ? MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, (const char *)path, (int)n, NULL, 0) : 0; wchar_t *w = k > 0 ? calloc((size_t)k + 1, sizeof(*w)) : NULL, *c = k > 0 ? calloc((size_t)k + 3, sizeof(*c)) : NULL; BOOL ok = FALSE;
    if (w && c) {
        MultiByteToWideChar(CP_UTF8, 0, (const char *)path, (int)n, w, k); c[0] = L'"'; memcpy(c + 1, w, (size_t)k * sizeof(*w)); c[k + 1] = L'"';
        STARTUPINFOW s = { .cb = sizeof(s) }; PROCESS_INFORMATION p; DWORD how = DETACHED_PROCESS | CREATE_NEW_PROCESS_GROUP | CREATE_DEFAULT_ERROR_MODE;
        ok = CreateProcessW(w, c, NULL, NULL, FALSE, how | CREATE_BREAKAWAY_FROM_JOB, NULL, NULL, &s, &p) || CreateProcessW(w, c, NULL, NULL, FALSE, how, NULL, NULL, &s, &p);
        if (ok) { CloseHandle(p.hThread); CloseHandle(p.hProcess); }
    }
    free(w); free(c); return ok;
}
void vl_wait(uint32_t ms) { Sleep(ms); }

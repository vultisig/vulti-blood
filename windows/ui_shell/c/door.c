// The helpers' sockets on Windows: AF_UNIX by Winsock, as the released app has them (WindowsCaller.kt), since Blood's std has none there. This side listens,
// reads and writes whole frames, and tells what Windows knows of a caller; windows/ui_shell/doors_win.blood says who may come in. Until it has, nothing that a
// caller sent is read. A thread for each door and each connection, which waits. SECRET: the frames; each copy is wiped.
#define WIN32_LEAN_AND_MEAN
#include <winsock2.h>
#include <afunix.h>
#include <windows.h>
#include <winternl.h>
#include <shlobj.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

enum { CAME = 1, FRAME = 2, MOST_OPEN = 64, DOORS = 4 };
typedef struct Conn { SOCKET s; uint32_t id, door, pid, n; uint8_t *in, *out; uint32_t out_n; bool may, ended, told, queued; HANDLE turn; wchar_t *maker; struct Conn *next; } Conn;
typedef struct { SOCKET s; HANDLE thread; wchar_t *path; } Listen;
typedef struct Event { uint32_t kind, conn; struct Event *next; } Event;
static SRWLOCK g_mu = SRWLOCK_INIT; static CONDITION_VARIABLE g_more = CONDITION_VARIABLE_INIT, g_less = CONDITION_VARIABLE_INIT;
static Conn *g_conns; static Listen g_doors[DOORS]; static uint32_t g_door_n, g_last, g_open, g_most; static Event *g_first, **g_end = &g_first; static bool g_stop;

static wchar_t *wide(const uint8_t *s, uint64_t n) {
    int k = n && n < 32768 ? MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, (const char *)s, (int)n, NULL, 0) : 0; wchar_t *w = k > 0 ? calloc((size_t)k + 1u, sizeof(*w)) : NULL;
    if (w) { MultiByteToWideChar(CP_UTF8, 0, (const char *)s, (int)n, w, k); for (wchar_t *c = w; *c; c++) if (*c == L'/') *c = L'\\'; }
    return w;
}
static int64_t utf8(const wchar_t *w, uint8_t *out, uint64_t cap) {
    int n = w ? WideCharToMultiByte(CP_UTF8, WC_ERR_INVALID_CHARS, w, -1, NULL, 0, NULL, NULL) : 0; if (n <= 0 || (uint64_t)n > cap) return -1;
    return WideCharToMultiByte(CP_UTF8, WC_ERR_INVALID_CHARS, w, -1, (char *)out, n, NULL, NULL) - 1;
}

// ---- What Windows knows of a process

static wchar_t *image(DWORD pid) {
    HANDLE h = OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, FALSE, pid); if (!h) return NULL;
    DWORD n = 32768; wchar_t *w = calloc(n, sizeof(*w)); if (w && !QueryFullProcessImageNameW(h, 0, w, &n)) { free(w); w = NULL; }
    CloseHandle(h); return w;
}
// Who made the pipe that `pid` reads as its stdin, if that process still has the pipe open: else its number may be another's by now. 0: not known. A browser makes
// that pipe itself; the parent of a process proves nothing on Windows. It waits while `pid` itself waits to read the pipe, so it is asked on the caller's thread,
// once a frame has come: a helper then waits for the answer to it.
static DWORD stdin_maker(DWORD pid) {
    typedef NTSTATUS (NTAPI *AskProcess)(HANDLE, int, void *, ULONG, ULONG *); typedef NTSTATUS (NTAPI *AskFile)(HANDLE, IO_STATUS_BLOCK *, void *, ULONG, int);
    HMODULE nt = GetModuleHandleW(L"ntdll.dll"); AskProcess process = (AskProcess)(void *)GetProcAddress(nt, "NtQueryInformationProcess"); AskFile file = (AskFile)(void *)GetProcAddress(nt, "NtQueryInformationFile");
    HANDLE h = OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION | PROCESS_VM_READ | PROCESS_DUP_HANDLE, FALSE, pid), pipe = NULL, theirs = NULL; DWORD maker = 0, who = 0;
    PROCESS_BASIC_INFORMATION b = { 0 }; uint8_t *params = NULL; uint64_t *held = NULL; IO_STATUS_BLOCK io;
    if (!h || !process || !file) goto out;
    // PEB.ProcessParameters and RTL_USER_PROCESS_PARAMETERS.StandardInput of a 64-bit process.
    if (process(h, 0, &b, sizeof(b), NULL) || !b.PebBaseAddress || !ReadProcessMemory(h, (uint8_t *)b.PebBaseAddress + 0x20, &params, 8, NULL) || !params || !ReadProcessMemory(h, params + 0x20, &theirs, 8, NULL) || !theirs) goto out;
    if (!DuplicateHandle(h, theirs, GetCurrentProcess(), &pipe, 0, FALSE, DUPLICATE_SAME_ACCESS)) { pipe = NULL; goto out; }
    if (!GetNamedPipeServerProcessId(pipe, &who)) goto out;
    held = calloc(1025, 8);   // FileProcessIdsUsingFileInformation: a count, then the numbers
    if (held && !file(pipe, &io, held, 1025 * 8, 47)) { uint32_t n = (uint32_t)held[0]; for (uint32_t i = 0; i < n && i < 1024; i++) if (held[1 + i] == who) maker = who; }
out:
    free(held); if (pipe) CloseHandle(pipe); if (h) CloseHandle(h);
    return maker;
}

// ---- The connections

static void tell(uint32_t kind, uint32_t conn) { Event *e = calloc(1, sizeof(*e)); if (!e) return; e->kind = kind; e->conn = conn; *g_end = e; g_end = &e->next; WakeAllConditionVariable(&g_more); }
static Conn *of(uint32_t id) { for (Conn *c = g_conns; c; c = c->next) if (c->id == id) return c; return NULL; }
static void wiped(uint8_t **p, uint32_t n) { if (*p) { SecureZeroMemory(*p, n); free(*p); *p = NULL; } }
static bool all_of(SOCKET s, uint8_t *p, uint32_t n, bool out) {
    while (n) { int k = out ? send(s, (char *)p, (int)n, 0) : recv(s, (char *)p, (int)n, 0); if (k <= 0) return false; p += k; n -= (uint32_t)k; }
    return true;
}
static DWORD WINAPI talk(LPVOID arg) {
    Conn *c = arg;
    WaitForSingleObject(c->turn, INFINITE);   // until it may come in, or may not
    while (c->may && !c->ended) {
        uint8_t h[4]; if (!all_of(c->s, h, 4, false)) break;
        uint32_t n = h[0] | h[1] << 8 | h[2] << 16 | (uint32_t)h[3] << 24; if (n > g_most) break;
        uint8_t *b = calloc(1, n + 1u); if (!b) break;
        if (!all_of(c->s, b, n, false)) { wiped(&b, n); break; }
        if (!c->maker) { DWORD m = stdin_maker(c->pid); c->maker = m ? image(m) : NULL; if (!c->maker) c->maker = calloc(1, sizeof(wchar_t)); }
        AcquireSRWLockExclusive(&g_mu); bool on = !c->ended; if (on) { c->in = b; c->n = n; tell(FRAME, c->id); } ReleaseSRWLockExclusive(&g_mu);
        if (!on) { wiped(&b, n); break; }
        WaitForSingleObject(c->turn, INFINITE);
        AcquireSRWLockExclusive(&g_mu); uint8_t *o = c->out; uint32_t on_n = c->out_n; c->out = NULL; ReleaseSRWLockExclusive(&g_mu);
        if (!o) break;
        bool sent = all_of(c->s, o, on_n, true); wiped(&o, on_n); if (!sent) break;
    }
    AcquireSRWLockExclusive(&g_mu);
    for (Conn **q = &g_conns; *q; q = &(*q)->next) if (*q == c) { *q = c->next; break; }
    ReleaseSRWLockExclusive(&g_mu);
    shutdown(c->s, SD_BOTH); closesocket(c->s); wiped(&c->in, c->n); wiped(&c->out, c->out_n); free(c->maker); CloseHandle(c->turn); free(c);
    AcquireSRWLockExclusive(&g_mu); g_open--; WakeAllConditionVariable(&g_less); ReleaseSRWLockExclusive(&g_mu);
    return 0;
}
static DWORD WINAPI wait_at(LPVOID arg) {
    uint32_t door = (uint32_t)(uintptr_t)arg; SOCKET at = g_doors[door].s;
    for (;;) {
        SOCKET s = accept(at, NULL, NULL);
        if (s == INVALID_SOCKET) { if (!g_stop && WSAGetLastError() == WSAECONNRESET) continue; return 0; }   // that caller left before it was answered
        SetHandleInformation((HANDLE)s, HANDLE_FLAG_INHERIT, 0);
        ULONG pid = 0; DWORD n = 0; bool known = !WSAIoctl(s, SIO_AF_UNIX_GETPEERPID, NULL, 0, &pid, sizeof(pid), &n, NULL, NULL) && pid;
        Conn *c = known ? calloc(1, sizeof(*c)) : NULL; HANDLE turn = c ? CreateEventW(NULL, FALSE, FALSE, NULL) : NULL, t = NULL;
        AcquireSRWLockExclusive(&g_mu);
        if (turn && !g_stop && g_open < MOST_OPEN) {
            *c = (Conn){ .s = s, .id = ++g_last, .door = door + 1, .pid = pid, .turn = turn, .next = g_conns };
            if ((t = CreateThread(NULL, 0, talk, c, 0, NULL))) { g_conns = c; g_open++; tell(CAME, c->id); }
        }
        ReleaseSRWLockExclusive(&g_mu);
        if (t) { CloseHandle(t); continue; }
        if (turn) CloseHandle(turn);
        free(c); closesocket(s);
    }
}

static bool address(const uint8_t *path, uint64_t n, struct sockaddr_un *a) {
    memset(a, 0, sizeof(*a)); a->sun_family = AF_UNIX; if (!n || n >= sizeof(a->sun_path)) return false;
    memcpy(a->sun_path, path, n); for (uint64_t i = 0; i < n; i++) if (a->sun_path[i] == '/') a->sun_path[i] = '\\';
    return true;
}
// 0: ready. `most`: the longest frame.
int32_t vd_begin(uint32_t most) { WSADATA d; g_most = most; g_stop = false; return WSAStartup(0x0202, &d); }
// The door's number, from 1; 0: it cannot be had; -1: another process answers there, and nothing was done to it. A socket's file that nobody answers at is an
// earlier run's and goes; any other file stays.
int32_t vd_open(const uint8_t *path, uint64_t n) {
    struct sockaddr_un a; wchar_t *w = wide(path, n); if (!w || !address(path, n, &a) || g_door_n == DOORS) { free(w); return 0; }
    WIN32_FIND_DATAW f; HANDLE h = FindFirstFileW(w, &f);
    if (h != INVALID_HANDLE_VALUE) {
        FindClose(h); bool ours = (f.dwFileAttributes & FILE_ATTRIBUTE_REPARSE_POINT) && f.dwReserved0 == IO_REPARSE_TAG_AF_UNIX;
        SOCKET t = ours ? socket(AF_UNIX, SOCK_STREAM, 0) : INVALID_SOCKET; bool answers = t != INVALID_SOCKET && !connect(t, (struct sockaddr *)&a, sizeof(a));
        if (t != INVALID_SOCKET) closesocket(t);
        if (answers || !ours || !DeleteFileW(w)) { free(w); return answers ? -1 : 0; }
    }
    SOCKET s = WSASocketW(AF_UNIX, SOCK_STREAM, 0, NULL, 0, WSA_FLAG_OVERLAPPED | WSA_FLAG_NO_HANDLE_INHERIT);
    if (s == INVALID_SOCKET || bind(s, (struct sockaddr *)&a, sizeof(a)) || listen(s, 64)) { if (s != INVALID_SOCKET) closesocket(s); free(w); return 0; }
    uint32_t i = g_door_n; g_doors[i] = (Listen){ .s = s, .path = w };
    if (!(g_doors[i].thread = CreateThread(NULL, 0, wait_at, (LPVOID)(uintptr_t)i, 0, NULL))) { closesocket(s); DeleteFileW(w); free(w); return 0; }
    return (int32_t)++g_door_n;
}
// Waits. What came: CAME, a caller who waits to be let in, or FRAME; `out`: its connection, the door, its process, the frame's length. 0: it is over.
int32_t vd_next(uint32_t *out, uint64_t n) {
    if (n < 4) return 0;
    AcquireSRWLockExclusive(&g_mu);
    for (;;) {
        while (!g_first && !g_stop) SleepConditionVariableSRW(&g_more, &g_mu, INFINITE, 0);
        if (g_stop) { ReleaseSRWLockExclusive(&g_mu); return 0; }
        Event *e = g_first; g_first = e->next; if (!g_first) g_end = &g_first;
        Conn *c = of(e->conn); uint32_t kind = e->kind; free(e); if (!c) continue;
        out[0] = c->id; out[1] = c->door; out[2] = c->pid; out[3] = c->n; ReleaseSRWLockExclusive(&g_mu); return (int32_t)kind;
    }
}
// `may`: it is heard from here on; else it is closed.
void vd_let(uint32_t conn, uint32_t may) {
    AcquireSRWLockExclusive(&g_mu); Conn *c = of(conn);
    if (c) { if (may && !c->told) c->may = c->told = true; else { c->ended = true; shutdown(c->s, SD_BOTH); } SetEvent(c->turn); }
    ReleaseSRWLockExclusive(&g_mu);
}
// The frame that waits, once. SECRET.
int64_t vd_take(uint32_t conn, uint8_t *out, uint64_t cap) {
    int64_t r = -1; AcquireSRWLockExclusive(&g_mu); Conn *c = of(conn);
    if (c && c->in && c->n <= cap) { memcpy(out, c->in, c->n); r = c->n; wiped(&c->in, c->n); }
    ReleaseSRWLockExclusive(&g_mu); return r;
}
// The reply, a whole frame. SECRET.
void vd_answer(uint32_t conn, const uint8_t *b, uint64_t n) {
    uint8_t *o = n && n <= (uint64_t)g_most + 4 ? malloc((size_t)n) : NULL; if (o) memcpy(o, b, n);
    AcquireSRWLockExclusive(&g_mu); Conn *c = of(conn); if (c && !c->out) { c->out = o; c->out_n = (uint32_t)n; o = NULL; SetEvent(c->turn); } ReleaseSRWLockExclusive(&g_mu);
    wiped(&o, (uint32_t)n);
}
// Every door and connection ends; what lies here is wiped.
void vd_stop(void) {
    AcquireSRWLockExclusive(&g_mu); g_stop = true; for (Conn *c = g_conns; c; c = c->next) { c->ended = true; shutdown(c->s, SD_BOTH); SetEvent(c->turn); }
    WakeAllConditionVariable(&g_more); ReleaseSRWLockExclusive(&g_mu);
    for (uint32_t i = 0; i < g_door_n; i++) { closesocket(g_doors[i].s); WaitForSingleObject(g_doors[i].thread, 2000); CloseHandle(g_doors[i].thread); DeleteFileW(g_doors[i].path); free(g_doors[i].path); }
    g_door_n = 0;
    AcquireSRWLockExclusive(&g_mu); while (g_open && SleepConditionVariableSRW(&g_less, &g_mu, 2000, 0)) { } while (g_first) { Event *e = g_first; g_first = e->next; free(e); } g_end = &g_first; ReleaseSRWLockExclusive(&g_mu);
}
// IMAGE of a process, MAKER of the pipe that a connection's program reads, a file's REAL name (no link, no short name), the two folders of PROGRAMS. -1: not known.
enum { IMAGE = 1, MAKER, REAL, PROGRAMS };
int64_t vd_about(uint32_t what, uint32_t n, const uint8_t *text, uint64_t tn, uint8_t *out, uint64_t cap) {
    wchar_t *w = NULL; int64_t r = -1;
    if (what == IMAGE) w = image(n);
    if (what == MAKER) { AcquireSRWLockExclusive(&g_mu); Conn *c = of(n); if (c && c->maker && *c->maker) w = _wcsdup(c->maker); ReleaseSRWLockExclusive(&g_mu); }
    if (what == REAL) {
        wchar_t *p = wide(text, tn); HANDLE h = p ? CreateFileW(p, 0, FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE, NULL, OPEN_EXISTING, FILE_FLAG_BACKUP_SEMANTICS, NULL) : INVALID_HANDLE_VALUE; free(p);
        if (h != INVALID_HANDLE_VALUE) { if ((w = calloc(32768, sizeof(*w)))) { DWORD k = GetFinalPathNameByHandleW(h, w, 32768, FILE_NAME_NORMALIZED | VOLUME_NAME_DOS); if (!k || k >= 32768) *w = 0; } CloseHandle(h); }
    }
    if (what == PROGRAMS) {   // asked of Windows, not read from the environment, which whoever started the app could have set
        PWSTR f = NULL; if (SUCCEEDED(SHGetKnownFolderPath(n ? &FOLDERID_ProgramFilesX86 : &FOLDERID_ProgramFiles, 0, NULL, &f))) w = _wcsdup(f); CoTaskMemFree(f);
    }
    if (w && *w) r = utf8(w, out, cap);
    free(w); return r;
}

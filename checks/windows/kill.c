// kill.exe STEP FOLDER PROGRAM ARGS...      runs the program as a debugger does and ends it in the middle of a save. Counted is each call to Windows that changes a file under
// FOLDER (a file made, a write, a sync, a rename, a delete, a length, the times), from the moment the program has made FOLDER\held (the walk's `hold`). At step STEP the
// program is ended before the call, or for a write after half of its bytes. STEP 0: never. Says each step, and "killed at N" or "ended CODE". For killed.py.
// The calls are met where every one of them passes, at their first instruction in ntdll, which is then done for them: no thread ever runs past a place it would be seen at.
#include <windows.h>
#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <wchar.h>
#ifdef _M_ARM64
typedef UINT32 insn; static const insn STOP = 0xD43E0000u;                          // brk #0xF000
#define PC(c) (c).Pc
#define ARG(c, i) ((c).X[i])
#else
typedef unsigned char insn; static const insn STOP = 0xCC;
#define PC(c) (c).Rip
#endif
enum { MAKE, WRITE, SYNC, SYNC2, SET, DEL, KINDS };
static const char *NAME[KINDS] = { "NtCreateFile", "NtWriteFile", "NtFlushBuffersFile", "NtFlushBuffersFileEx", "NtSetInformationFile", "NtDeleteFile" };
static HANDLE g_p; static char *g_at[KINDS], *g_far; static wchar_t g_in[1024]; static size_t g_len; static int g_on, g_n, g_step;
static DWORD64 get(DWORD64 at, size_t n) { DWORD64 v = 0; ReadProcessMemory(g_p, (void *)at, &v, n, NULL); return v; }
static bool put(void *at, const void *b, size_t n) { SIZE_T k; bool ok = WriteProcessMemory(g_p, at, b, n, &k) && k == n; FlushInstructionCache(g_p, at, n); return ok; }
#ifndef _M_ARM64
static DWORD64 ARG(CONTEXT c, int i) { return i == 0 ? c.Rcx : i == 1 ? c.Rdx : i == 2 ? c.R8 : i == 3 ? c.R9 : get(c.Rsp + 8 + 8 * i, 8); }
#endif
// What of the path lies under the folder, or NULL.
static const wchar_t *under(const wchar_t *w) { if (!wcsncmp(w, L"\\??\\", 4) || !wcsncmp(w, L"\\\\?\\", 4)) w += 4; return !_wcsnicmp(w, g_in, g_len) && (w[g_len] == L'\\' || w[g_len] == L'/') ? w + g_len + 1 : NULL; }
static const wchar_t *of_handle(DWORD64 h, wchar_t *w) {
    HANDLE d; if (!DuplicateHandle(g_p, (HANDLE)h, GetCurrentProcess(), &d, 0, FALSE, DUPLICATE_SAME_ACCESS)) return NULL;
    DWORD n = GetFileType(d) == FILE_TYPE_DISK ? GetFinalPathNameByHandleW(d, w, 2048, 0) : 0; CloseHandle(d); return n && n < 2048 ? under(w) : NULL;
}
static const wchar_t *of_name(DWORD64 attributes, wchar_t *w) {
    DWORD64 u = get(attributes + 16, 8); size_t n = (size_t)get(u, 2); if (!u || n > 4000) return NULL;
    SIZE_T k; if (!ReadProcessMemory(g_p, (void *)get(u + 8, 8), w, n, &k)) return NULL; w[n / 2] = 0; return under(w);
}
// What the call is, or NULL for one that changes nothing of ours.
static const char *what(int kind, CONTEXT *c, const wchar_t **path, wchar_t *w) {
    const char *is = NULL;
    switch (kind) {
    case MAKE: if ((ARG(*c, 7) & 0xFFFFFFFF) == 1) return NULL; *path = of_name(ARG(*c, 2), w); is = "make"; break;
    case WRITE: *path = of_handle(ARG(*c, 0), w); is = "write"; break;
    case SYNC: case SYNC2: *path = of_handle(ARG(*c, 0), w); is = "sync"; break;
    case DEL: *path = of_name(ARG(*c, 0), w); is = "delete"; break;
    case SET: switch (ARG(*c, 4) & 0xFFFFFFFF) { case 4: is = "times"; break; case 10: case 65: is = "rename"; break; case 13: case 64: is = "delete"; break; case 19: case 20: is = "length"; break; default: return NULL; } *path = of_handle(ARG(*c, 0), w); break;
    }
    if (!*path) return NULL;
    if (!wcsncmp(*path, L"held", 4) || !wcsncmp(*path, L".held.", 6)) { if (!strcmp(is, "rename")) g_on = 1; return NULL; }   // it is made beside its name and then takes it
    return g_on ? is : NULL;
}
static bool places(void) {
    HMODULE m = GetModuleHandleA("ntdll.dll"); if (!(g_far = VirtualAllocEx(g_p, NULL, 4096, MEM_COMMIT | MEM_RESERVE, PAGE_EXECUTE_READWRITE))) return false;
    for (int i = 0; i < KINDS; i++) {
        g_at[i] = (char *)GetProcAddress(m, NAME[i]); if (!g_at[i] && i == SYNC2) continue; if (!g_at[i]) { printf("no %s\n", NAME[i]); return false; }
#ifdef _M_ARM64
        UINT32 first; memcpy(&first, g_at[i], 4); if ((first & 0xFFE0001F) != 0xD4000001u) { printf("%s begins otherwise: %08x\n", NAME[i], first); return false; }
        UINT32 two[2] = { first, 0xD65F03C0u }; if (!put(g_far + 16 * i, two, 8)) return false;                                                                                       // svc, ret
#else
        if (memcmp(g_at[i], "\x4C\x8B\xD1", 3)) { printf("%s begins otherwise: %02x %02x %02x\n", NAME[i], (unsigned char)g_at[i][0], (unsigned char)g_at[i][1], (unsigned char)g_at[i][2]); return false; }   // mov r10, rcx
#endif
        if (!put(g_at[i], &STOP, sizeof(STOP))) { printf("%s not reached: %lu\n", NAME[i], GetLastError()); return false; }
    }
    return put(g_far + 512, &STOP, sizeof(STOP));
}
int main(int n, char **a) {
    setvbuf(stdout, NULL, _IONBF, 0); if (n < 4) return 2; g_step = atoi(a[1]);
    wchar_t v[1024]; HANDLE f = CreateFileA(a[2], 0, 7, NULL, OPEN_EXISTING, FILE_FLAG_BACKUP_SEMANTICS, NULL); if (f == INVALID_HANDLE_VALUE || !GetFinalPathNameByHandleW(f, v, 1024, 0)) { puts("no folder"); return 2; }
    CloseHandle(f); wcscpy(g_in, wcsncmp(v, L"\\\\?\\", 4) ? v : v + 4); g_len = wcslen(g_in);
    char c[4000] = ""; for (int i = 3; i < n; i++) { if (strlen(c) + strlen(a[i]) + 4 > 4000) return 2; strcat(c, "\""); strcat(c, a[i]); strcat(c, i + 1 < n ? "\" " : "\""); }
    STARTUPINFOA s = { .cb = sizeof(s) }; PROCESS_INFORMATION p; if (!CreateProcessA(NULL, c, NULL, NULL, TRUE, DEBUG_ONLY_THIS_PROCESS, NULL, NULL, &s, &p)) { printf("not started: %lu\n", GetLastError()); return 3; }
    g_p = p.hProcess; bool begun = false, dead = false; DEBUG_EVENT e; static wchar_t w[2100];
    for (;;) {
        if (!WaitForDebugEvent(&e, 180000)) { puts("nothing for three minutes"); TerminateProcess(g_p, 1); return 4; }
        DWORD go = DBG_CONTINUE;
        if (e.dwDebugEventCode == EXIT_PROCESS_DEBUG_EVENT) { if (dead) printf("killed at %d\n", g_step); else printf("ended %lu after %d\n", e.u.ExitProcess.dwExitCode, g_n); ContinueDebugEvent(e.dwProcessId, e.dwThreadId, go); return 0; }
        if (e.dwDebugEventCode == CREATE_PROCESS_DEBUG_EVENT && e.u.CreateProcessInfo.hFile) CloseHandle(e.u.CreateProcessInfo.hFile);
        if (e.dwDebugEventCode == LOAD_DLL_DEBUG_EVENT && e.u.LoadDll.hFile) CloseHandle(e.u.LoadDll.hFile);
        if (e.dwDebugEventCode == EXCEPTION_DEBUG_EVENT && !dead) {
            char *at = e.u.Exception.ExceptionRecord.ExceptionAddress; go = DBG_EXCEPTION_NOT_HANDLED;
            if (e.u.Exception.ExceptionRecord.ExceptionCode == EXCEPTION_BREAKPOINT) {
                int kind = 0; while (kind < KINDS && g_at[kind] != at) kind++;
                if (!begun) { begun = true; if (!places()) { TerminateProcess(g_p, 1); return 5; } go = DBG_CONTINUE; }
                else if (at == g_far + 512) { TerminateProcess(g_p, 9); dead = true; go = DBG_CONTINUE; }
                else if (kind < KINDS) {
                    go = DBG_CONTINUE; HANDLE t = OpenThread(THREAD_GET_CONTEXT | THREAD_SET_CONTEXT, FALSE, e.dwThreadId); CONTEXT r; memset(&r, 0, sizeof(r)); r.ContextFlags = CONTEXT_CONTROL | CONTEXT_INTEGER;
                    if (!t || !GetThreadContext(t, &r)) { printf("no thread: %lu\n", GetLastError()); TerminateProcess(g_p, 1); return 6; }
                    const wchar_t *path = NULL; const char *is = what(kind, &r, &path, w);
                    if (is) {
                        g_n++; printf("%d %s %ls\n", g_n, is, path);
                        if (g_n == g_step && kind != WRITE) { TerminateProcess(g_p, 9); dead = true; }
#ifdef _M_ARM64
                        if (g_n == g_step && !dead) { r.X[6] = (UINT32)r.X[6] / 2; r.Lr = (DWORD64)(g_far + 512); }
                    }
                    PC(r) = (DWORD64)(g_far + 16 * kind);
#else
                        if (g_n == g_step && !dead) { UINT32 half = (UINT32)ARG(r, 6) / 2; DWORD64 back = (DWORD64)(g_far + 512); if (!put((void *)(r.Rsp + 56), &half, 4) || !put((void *)r.Rsp, &back, 8)) puts("the half was not set"); }
                    }
                    r.R10 = r.Rcx; PC(r) = (DWORD64)(at + 3);
#endif
                    if (!dead && !SetThreadContext(t, &r)) { printf("not set: %lu\n", GetLastError()); TerminateProcess(g_p, 1); return 7; } CloseHandle(t);
                }
            }
        }
        ContinueDebugEvent(e.dwProcessId, e.dwThreadId, go);
    }
}

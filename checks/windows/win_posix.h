/* What mac/blood-ffi's search programs (residue*.c) ask of a POSIX system, by Windows: the list of this process's writable memory in the form of
 * /proc/self/maps, a thread, and the random bytes of Blood's std, which are the programs' own getentropy's. For these tests alone. */
#include <windows.h>
#undef small
#undef TEXT
#include <fcntl.h>
#include <io.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#define vulti_blood_thread_enter blood_thread_enter
#define vulti_blood_thread_leave blood_thread_leave
#define vulti_blood_last_trap_code blood_last_trap_code
static FILE *win_fopen(const char *path, const char *how) {
    if (strcmp(path, "/proc/self/maps")) return fopen(path, *how == 'r' ? "rb" : "wb");
    char name[64]; snprintf(name, sizeof name, "maps.%lu", (unsigned long)GetCurrentProcessId());
    FILE *f = fopen(name, "w+bD"); MEMORY_BASIC_INFORMATION m;
    if (!f) { puts("no list of the memory"); exit(3); }
    for (uint8_t *p = 0; VirtualQuery(p, &m, sizeof m); p = (uint8_t *)m.BaseAddress + m.RegionSize) {
        int w = m.State == MEM_COMMIT && !(m.Protect & (PAGE_GUARD | PAGE_NOACCESS)) && (m.Protect & (PAGE_READWRITE | PAGE_WRITECOPY | PAGE_EXECUTE_READWRITE | PAGE_EXECUTE_WRITECOPY));
        /* Wine lists a few pages that cannot be read: each is tried, by a call that fails and does not fault. */
        uint8_t *a = m.BaseAddress, *end = a + m.RegionSize, *from = a, one; SIZE_T got;
        for (uint8_t *q = a; w && q <= end; q += 4096) {
            if (q < end && ReadProcessMemory(GetCurrentProcess(), q, &one, 1, &got) && got == 1) continue;
            if (q > from) fprintf(f, "%llx-%llx rw-p\n", (unsigned long long)from, (unsigned long long)q);
            from = q + 4096;
        }
    }
    rewind(f); return f;
}
#define fopen win_fopen
typedef HANDLE pthread_t;
typedef struct { void *(*f)(void *); void *a; } Begin;
static DWORD WINAPI begin_thread(LPVOID p) { Begin b = *(Begin *)p; free(p); b.f(b.a); return 0; }
static int pthread_create(pthread_t *t, void *how, void *(*f)(void *), void *a) { (void)how; Begin *b = malloc(sizeof *b); b->f = f; b->a = a; return (*t = CreateThread(0, 0, begin_thread, b, 0, 0)) ? 0 : 1; }
static int pthread_join(pthread_t t, void *r) { (void)r; return WaitForSingleObject(t, INFINITE) == WAIT_OBJECT_0 && CloseHandle(t) ? 0 : 1; }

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
/* The registers that a copy goes through hold the last 16 bytes of a text, just what is searched for, and Wine writes them down above its own stack at each
 * system call. That is the machine's, no copy of the core's: they are emptied before the memory is listed. */
static void empty_registers(void) {
    __asm__ volatile("pxor %%xmm0,%%xmm0; pxor %%xmm1,%%xmm1; pxor %%xmm2,%%xmm2; pxor %%xmm3,%%xmm3; pxor %%xmm4,%%xmm4; pxor %%xmm5,%%xmm5; pxor %%xmm6,%%xmm6; pxor %%xmm7,%%xmm7;"
        "pxor %%xmm8,%%xmm8; pxor %%xmm9,%%xmm9; pxor %%xmm10,%%xmm10; pxor %%xmm11,%%xmm11; pxor %%xmm12,%%xmm12; pxor %%xmm13,%%xmm13; pxor %%xmm14,%%xmm14; pxor %%xmm15,%%xmm15"
        ::: "xmm0", "xmm1", "xmm2", "xmm3", "xmm4", "xmm5", "xmm6", "xmm7", "xmm8", "xmm9", "xmm10", "xmm11", "xmm12", "xmm13", "xmm14", "xmm15");
}
static FILE *win_fopen(const char *path, const char *how) {
    if (strcmp(path, "/proc/self/maps")) return fopen(path, *how == 'r' ? "rb" : "wb");
    if (!getenv("REGISTERS")) empty_registers();
    char name[64]; snprintf(name, sizeof name, "maps.%lu", (unsigned long)GetCurrentProcessId());
    FILE *f = fopen(name, "w+bD"); MEMORY_BASIC_INFORMATION m;
    if (!f) { puts("no list of the memory"); exit(3); }
    for (uint8_t *p = 0; VirtualQuery(p, &m, sizeof m); p = (uint8_t *)m.BaseAddress + m.RegionSize) {
        int w = m.State == MEM_COMMIT && !(m.Protect & (PAGE_GUARD | PAGE_NOACCESS)) && (m.Protect & (PAGE_READWRITE | PAGE_WRITECOPY | PAGE_EXECUTE_READWRITE | PAGE_EXECUTE_WRITECOPY));
        /* Wine lists a few pages that cannot be read: each is tried, by a call that fails and does not fault; a region that is as it was is not tried again. */
        static struct { uint8_t *at; SIZE_T n; int whole; } seen[4096]; static int last; int i = 0;
        uint8_t *a = m.BaseAddress, *end = a + m.RegionSize, *from = a, one; SIZE_T got;
        while (w && i < last && (seen[i].at != a || seen[i].n != m.RegionSize)) i++;
        if (w && i < last && seen[i].whole) { fprintf(f, "%llx-%llx rw-p\n", (unsigned long long)a, (unsigned long long)end); continue; }
        for (uint8_t *q = a; w && q <= end; q += 4096) {
            if (q < end && ReadProcessMemory(GetCurrentProcess(), q, &one, 1, &got) && got == 1) continue;
            if (q > from) fprintf(f, "%llx-%llx rw-p\n", (unsigned long long)from, (unsigned long long)q);
            if (q == end && from == a && last < 4096) { seen[last].at = a; seen[last].n = m.RegionSize; seen[last++].whole = 1; }
            from = q + 4096;
        }
    }
    rewind(f); return f;
}
#define fopen win_fopen
/* In the C library's own list and in the process's, where Blood's runtime reads. */
static int setenv(const char *name, const char *to, int over) { return !over && getenv(name) ? 0 : _putenv_s(name, to) ? -1 : 0; }
/* residue_calls in parts: CALL, one call by its name; PART, each fourth. */
static int mine(int op, const char *name) { const char *c = getenv("CALL"), *p = getenv("PART"); return c ? !strcmp(c, name) : !p || op % 4 == atoi(p); }
typedef HANDLE pthread_t;
typedef struct { void *(*f)(void *); void *a; } Begin;
static DWORD WINAPI begin_thread(LPVOID p) { Begin b = *(Begin *)p; free(p); b.f(b.a); return 0; }
static int pthread_create(pthread_t *t, void *how, void *(*f)(void *), void *a) { (void)how; Begin *b = malloc(sizeof *b); b->f = f; b->a = a; return (*t = CreateThread(0, 0, begin_thread, b, 0, 0)) ? 0 : 1; }
static int pthread_join(pthread_t t, void *r) { (void)r; return WaitForSingleObject(t, INFINITE) == WAIT_OBJECT_0 && CloseHandle(t) ? 0 : 1; }

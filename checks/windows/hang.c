// hang.exe FILE...        holds each file so that whoever replaces, removes or opens it waits in Windows until this program is ended: a batch oplock that is never given
//                         back, as a disk that does not answer. Says "holds N"; and "asked FILE" when somebody waits.
// hang.exe look PID TEXT  how often TEXT lies in that process's memory, in UTF-8 or UTF-16
#include <windows.h>
#include <winioctl.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
static int count(const unsigned char *b, size_t n, const unsigned char *w, size_t k) { int c = 0; for (size_t i = 0; i + k <= n; i++) if (b[i] == w[0] && !memcmp(b + i, w, k)) { c++; i += k - 1; } return c; }
int main(int n, char **a) {
    setvbuf(stdout, NULL, _IONBF, 0); if (n < 2) return 2;
    if (!strcmp(a[1], "look") && n == 4) {
        HANDLE p = OpenProcess(PROCESS_VM_READ | PROCESS_QUERY_INFORMATION, FALSE, (DWORD)strtoul(a[2], NULL, 10)); if (!p) { printf("no process: %lu\n", GetLastError()); return 3; }
        size_t k = strlen(a[3]); unsigned char *w = calloc(2, k + 1); for (size_t i = 0; i < k; i++) w[2 * i] = (unsigned char)a[3][i];
        int c = 0; size_t seen = 0; MEMORY_BASIC_INFORMATION m;
        for (char *at = 0; VirtualQueryEx(p, at, &m, sizeof(m)); at = (char *)m.BaseAddress + m.RegionSize) {
            if (m.State != MEM_COMMIT || (m.Protect & (PAGE_NOACCESS | PAGE_GUARD)) || m.Type == MEM_IMAGE) continue; unsigned char *b = malloc(m.RegionSize); SIZE_T got = 0;
            if (b && ReadProcessMemory(p, m.BaseAddress, b, m.RegionSize, &got) && got) { c += count(b, got, (unsigned char *)a[3], k) + count(b, got, w, 2 * k - 1); seen += got; } free(b);
        }
        printf("%d in %zu MB\n", c, seen >> 20); return 0;
    }
    enum { MOST = 60 }; HANDLE e[MOST]; OVERLAPPED o[MOST]; int k = 0; memset(o, 0, sizeof(o));
    for (int i = 1; i < n && k < MOST; i++) {
        HANDLE f = CreateFileA(a[i], GENERIC_READ, FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE, NULL, OPEN_EXISTING, FILE_FLAG_OVERLAPPED, NULL); e[k] = o[k].hEvent = CreateEventA(NULL, TRUE, FALSE, NULL);
        if (f != INVALID_HANDLE_VALUE && !DeviceIoControl(f, FSCTL_REQUEST_BATCH_OPLOCK, NULL, 0, NULL, 0, NULL, &o[k]) && GetLastError() == ERROR_IO_PENDING) k++; else printf("not held: %s, %lu\n", a[i], GetLastError());
    }
    printf("holds %d\n", k); if (!k) return 1; DWORD r = WaitForMultipleObjects((DWORD)k, e, FALSE, INFINITE); printf("asked %lu\n", r); Sleep(INFINITE); return 0;
}

// begin.exe R,G,B|red APP.EXE      starts an app as Explorer would and says, on one line: ms until the first screen's button is painted (told by its colour: that one, or
// this app's red), processor ms in the first 8 s, processor ms in 5 s at rest, private memory in MB, private working set in MB, how often its threads were woken in those 5 s. All of its processes, by a job; then ends them.
#include <windows.h>
#include <psapi.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
static double now(void) { LARGE_INTEGER t, f; QueryPerformanceCounter(&t); QueryPerformanceFrequency(&f); return 1000.0 * (double)t.QuadPart / (double)f.QuadPart; }
static double busy(HANDLE job) { JOBOBJECT_BASIC_ACCOUNTING_INFORMATION a; if (!QueryInformationJobObject(job, JobObjectBasicAccountingInformation, &a, sizeof(a), NULL)) return -1; return (double)(a.TotalUserTime.QuadPart + a.TotalKernelTime.QuadPart) / 10000.0; }
// How often the job's threads have begun to run: Windows counts it for each thread.
typedef LONG (NTAPI *Ask)(ULONG, void *, ULONG, ULONG *);
static double woken(HANDLE job) {
    static Ask ask; if (!ask) ask = (Ask)(void *)GetProcAddress(GetModuleHandleW(L"ntdll.dll"), "NtQuerySystemInformation"); static char room[1 << 23]; char ids[4096]; JOBOBJECT_BASIC_PROCESS_ID_LIST *l = (void *)ids; double all = 0;
    if (!ask || !QueryInformationJobObject(job, JobObjectBasicProcessIdList, l, sizeof ids, NULL) || ask(5, room, sizeof room, NULL)) return -1;
    // SYSTEM_PROCESS_INFORMATION: next at 0, threads at 4, id at 80; the threads from 256 on, 80 each, their switches at 64.
    for (char *q = room;; q += *(ULONG *)q) { ULONG_PTR id = *(ULONG_PTR *)(q + 80); for (DWORD k = 0; k < l->NumberOfProcessIdsInList; k++) if (l->ProcessIdList[k] == id) for (ULONG i = 0; i < *(ULONG *)(q + 4); i++) all += *(ULONG *)(q + 256 + 80 * i + 64); if (!*(ULONG *)q) break; }
    return all;
}
// The same by thread, on standard error: how often each began to run since the last call, and the name it goes by.
static void each(HANDLE job, const char *say) {
    static struct { ULONG_PTR id; ULONG n; } was[512]; static int k; Ask ask = (Ask)(void *)GetProcAddress(GetModuleHandleW(L"ntdll.dll"), "NtQuerySystemInformation"); static char room[1 << 23]; char ids[4096]; JOBOBJECT_BASIC_PROCESS_ID_LIST *l = (void *)ids;
    if (!ask || !QueryInformationJobObject(job, JobObjectBasicProcessIdList, l, sizeof ids, NULL) || ask(5, room, sizeof room, NULL)) return;
    if (!say) k = 0;
    for (char *q = room;; q += *(ULONG *)q) { ULONG_PTR id = *(ULONG_PTR *)(q + 80); for (DWORD p = 0; p < l->NumberOfProcessIdsInList; p++) if (l->ProcessIdList[p] == id) for (ULONG i = 0; i < *(ULONG *)(q + 4); i++) {
            char *h = q + 256 + 80 * i; ULONG_PTR tid = *(ULONG_PTR *)(h + 48); ULONG c = *(ULONG *)(h + 64); if (!say) { if (k < 512) { was[k].id = tid; was[k++].n = c; } continue; }
            for (int j = 0; j < k; j++) if (was[j].id == tid && c != was[j].n) { PWSTR name = NULL; HANDLE t = OpenThread(THREAD_QUERY_LIMITED_INFORMATION, FALSE, (DWORD)tid); if (t) { GetThreadDescription(t, &name); CloseHandle(t); } fprintf(stderr, "%s%lu %ls; ", say, c - was[j].n, name && *name ? name : L"-"); if (name) LocalFree(name); } }
        if (!*(ULONG *)q) break; }
    if (say) fprintf(stderr, "\n");
}
int main(int n, char **a) {
    if (n != 3) return 2;
    int r = -1, g = 0, b = 0; if (strcmp(a[1], "red")) sscanf(a[1], "%d,%d,%d", &r, &g, &b);
    SetProcessDPIAware(); HDC s = GetDC(NULL), m = CreateCompatibleDC(s); int w = GetSystemMetrics(SM_CXSCREEN), h = GetSystemMetrics(SM_CYSCREEN); void *bits = NULL;
    BITMAPINFO i = { .bmiHeader = { sizeof(BITMAPINFOHEADER), w, -h, 1, 32, BI_RGB } }; HBITMAP d = CreateDIBSection(s, &i, DIB_RGB_COLORS, &bits, NULL, 0); if (!d) return 3; SelectObject(m, d);
    HANDLE job = CreateJobObjectW(NULL, NULL); STARTUPINFOA si = { sizeof(si) }; PROCESS_INFORMATION p; char line[1024]; snprintf(line, sizeof line, "\"%s\"", a[2]);
    double t0 = now(), shown = -1; if (!CreateProcessA(NULL, line, NULL, NULL, FALSE, CREATE_SUSPENDED, NULL, NULL, &si, &p)) return 4;
    AssignProcessToJobObject(job, p.hProcess); ResumeThread(p.hThread);
    double c0 = -1;   // what the first 8 s cost, also where the button comes later
    while (now() - t0 < 60000) {
        if (c0 < 0 && now() - t0 >= 8000) c0 = busy(job);
        BitBlt(m, 0, 0, w, h, s, 0, 0, SRCCOPY); GdiFlush(); double t = now(); int k = 0;
        for (int y = 0; y < h; y += 4) for (int x = 0; x < w; x += 4) { const unsigned char *q = (unsigned char *)bits + 4 * ((size_t)y * w + x); int R = q[2], G = q[1], B = q[0];
            if (r < 0 ? R > 150 && G < 90 && B < 100 && R - G > 110 : abs(R - r) < 6 && abs(G - g) < 6 && abs(B - b) < 6) k++; }
        if (k > 100) { shown = t - t0; break; }
        Sleep(5);
    }
    if (now() - t0 < 8000) Sleep((DWORD)(8000 - (now() - t0)));
    if (c0 < 0) c0 = busy(job); double c1 = busy(job), k0 = woken(job); each(job, NULL); Sleep(5000); double wakes = woken(job) - k0, rest = busy(job) - c1, own = 0, set = 0; char room[4096]; JOBOBJECT_BASIC_PROCESS_ID_LIST *l = (void *)room;
    each(job, "woken ");
    if (QueryInformationJobObject(job, JobObjectBasicProcessIdList, l, sizeof room, NULL)) for (DWORD k = 0; k < l->NumberOfProcessIdsInList; k++) {
        HANDLE q = OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION | PROCESS_VM_READ, FALSE, (DWORD)l->ProcessIdList[k]); struct { PROCESS_MEMORY_COUNTERS_EX c; SIZE_T private_set; ULONG64 shared; } x = { 0 };
        if (q && GetProcessMemoryInfo(q, (void *)&x, sizeof x)) { own += (double)x.c.PrivateUsage; set += (double)x.private_set; } if (q) CloseHandle(q); }
    printf("%.0f %.0f %.0f %.1f %.1f %.0f\n", shown, c0, rest, own / 1048576, set / 1048576, wakes); TerminateJobObject(job, 0); return shown < 0; }

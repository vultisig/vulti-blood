// begin.exe R,G,B|own|both APP.EXE [ARGUMENTS]     starts an app as Explorer would and says, on one line: ms until its first screen is there (told by the colour of its button; `own`: this
// app lets no program picture its window, and Windows keeps that window back, cloaked, until its first frame is drawn: when it is let go; `both`: a build whose window can be pictured: when a page
// is seen in it, one ground and many colours on it; and on standard error when it was let go), processor ms in the first 8 s, processor ms in 5 s at rest, private memory in MB, private working set in MB, how often its threads were woken in those 5 s. All of its processes, by a job; then ends them.
#include <windows.h>
#include <psapi.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdbool.h>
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
            for (int j = 0; j < k; j++) if (was[j].id == tid && c != was[j].n) { PWSTR name = NULL; HANDLE t = OpenThread(THREAD_QUERY_LIMITED_INFORMATION, FALSE, (DWORD)tid); if (t) { GetThreadDescription(t, &name); CloseHandle(t); } wchar_t from[MAX_PATH] = L"-"; void *at = NULL;
                // One with no name goes by the file whose code it began in, and where in it.
                if (!name || !*name) { typedef LONG (NTAPI *Tell)(HANDLE, int, void *, ULONG, ULONG *); Tell tell = (Tell)(void *)GetProcAddress(GetModuleHandleW(L"ntdll.dll"), "NtQueryInformationThread"); HANDLE th = OpenThread(THREAD_QUERY_INFORMATION, FALSE, (DWORD)tid), pr = OpenProcess(PROCESS_QUERY_INFORMATION | PROCESS_VM_READ, FALSE, (DWORD)id); MEMORY_BASIC_INFORMATION mb;
                    if (th && pr && !tell(th, 9, &at, sizeof at, NULL) && GetMappedFileNameW(pr, at, from, MAX_PATH) && VirtualQueryEx(pr, at, &mb, sizeof mb)) { wchar_t *b = wcsrchr(from, L'\\'); if (b) memmove(from, b + 1, (wcslen(b + 1) + 1) * 2); at = (void *)((char *)at - (char *)mb.AllocationBase); } if (th) CloseHandle(th); if (pr) CloseHandle(pr); }
                fprintf(stderr, "%s%lu %ls", say, c - was[j].n, name && *name ? name : from); if (!name || !*name) fprintf(stderr, "+%llx", (unsigned long long)(ULONG_PTR)at); fprintf(stderr, "; "); if (name) LocalFree(name); } }
        if (!*(ULONG *)q) break; }
    if (say) fprintf(stderr, "\n");
}
// Each window of the job's that Windows calls visible: where it is, whether it is cloaked (kept from the screen till it is drawn), and whose window lies over its middle.
static BOOL CALLBACK window(HWND h, LPARAM job) {
    DWORD id = 0, cloaked = 0; BOOL in = FALSE; GetWindowThreadProcessId(h, &id); HANDLE p = OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, FALSE, id); if (p) { IsProcessInJob(p, (HANDLE)job, &in); CloseHandle(p); } if (!in || !IsWindowVisible(h)) return TRUE;
    typedef HRESULT (WINAPI *Dwm)(HWND, DWORD, void *, DWORD); static Dwm dwm; if (!dwm) dwm = (Dwm)(void *)GetProcAddress(LoadLibraryW(L"dwmapi.dll"), "DwmGetWindowAttribute"); if (dwm) dwm(h, 14, &cloaked, sizeof cloaked);
    RECT r; GetWindowRect(h, &r); POINT m = { (r.left + r.right) / 2, (r.top + r.bottom) / 2 }; HWND over = GetAncestor(WindowFromPoint(m), GA_ROOT); char mine[64] = "", its[64] = ""; GetClassNameA(h, mine, 64); if (over) GetClassNameA(over, its, 64);
    fprintf(stderr, "window %s, %ld,%ld to %ld,%ld, cloaked %lu, %s\n", mine, r.left, r.top, r.right, r.bottom, cloaked, over == h ? "on top" : its); return TRUE;
}
static bool g_up; static RECT g_at;
static BOOL CALLBACK up(HWND h, LPARAM job) { DWORD id = 0, cloaked = 1; BOOL in = FALSE; RECT r; if (!IsWindowVisible(h) || !GetWindowRect(h, &r) || r.right - r.left < 200 || r.bottom - r.top < 200) return TRUE; GetWindowThreadProcessId(h, &id); HANDLE p = OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, FALSE, id); if (p) { IsProcessInJob(p, (HANDLE)job, &in); CloseHandle(p); }
    typedef HRESULT (WINAPI *Dwm)(HWND, DWORD, void *, DWORD); static Dwm dwm; if (!dwm) dwm = (Dwm)(void *)GetProcAddress(LoadLibraryW(L"dwmapi.dll"), "DwmGetWindowAttribute"); if (in && !dwm(h, 14, &cloaked, sizeof cloaked) && !cloaked) g_up = true, g_at = r; return TRUE; }
int main(int n, char **a) {
    if (n < 3) return 2;
    int r = -1, g = 0, b = 0; bool both = !strcmp(a[1], "both"); if (both) r = 0; else if (strcmp(a[1], "own")) sscanf(a[1], "%d,%d,%d", &r, &g, &b);
    SetProcessDPIAware(); HDC s = GetDC(NULL), m = CreateCompatibleDC(s); int w = GetSystemMetrics(SM_CXSCREEN), h = GetSystemMetrics(SM_CYSCREEN); void *bits = NULL;
    BITMAPINFO i = { .bmiHeader = { sizeof(BITMAPINFOHEADER), w, -h, 1, 32, BI_RGB } }; HBITMAP d = CreateDIBSection(s, &i, DIB_RGB_COLORS, &bits, NULL, 0); if (!d) return 3; SelectObject(m, d);
    // The window that this runs in goes down: it would lie over the app's.
    HWND term = FindWindowW(L"CASCADIA_HOSTING_WINDOW_CLASS", NULL); if (term) ShowWindow(term, SW_MINIMIZE); if (GetConsoleWindow()) ShowWindow(GetConsoleWindow(), SW_MINIMIZE); Sleep(1000);
    HANDLE job = CreateJobObjectW(NULL, NULL); STARTUPINFOA si = { sizeof(si) }; PROCESS_INFORMATION p; char line[1024]; snprintf(line, sizeof line, "\"%s\"", a[2]); for (int k = 3; k < n; k++) { strncat(line, " \"", sizeof line - strlen(line) - 1); strncat(line, a[k], sizeof line - strlen(line) - 1); strncat(line, "\"", sizeof line - strlen(line) - 1); }
    double t0 = now(), shown = -1; if (!CreateProcessA(NULL, line, NULL, NULL, FALSE, CREATE_SUSPENDED, NULL, NULL, &si, &p)) return 4;
    AssignProcessToJobObject(job, p.hProcess); ResumeThread(p.hThread);
    double c0 = -1;   // what the first 8 s cost, also where the button comes later
    while (now() - t0 < 60000) {
        if (c0 < 0 && now() - t0 >= 8000) c0 = busy(job);
        if (r < 0) { EnumWindows(up, (LPARAM)job); if (g_up) { shown = now() - t0; break; } Sleep(2); continue; }
        if (both && !g_up) { EnumWindows(up, (LPARAM)job); if (g_up) fprintf(stderr, "let go after %.0f ms\n", now() - t0); }
        BitBlt(m, 0, 0, w, h, s, 0, 0, SRCCOPY); GdiFlush(); double t = now(); int k = 0;
        if (both) {
            if (!g_up) { Sleep(1); continue; }
            static unsigned c[4096]; static int many[4096]; int m2 = 0, all2 = 0, top = 0; for (int y = max(g_at.top, 0); y < min(g_at.bottom, h); y += 4) for (int x = max(g_at.left, 0); x < min(g_at.right, w); x += 4) { unsigned v = ((unsigned *)bits)[(size_t)y * w + x] & 0xFFFFFF; int j = 0; while (j < m2 && c[j] != v) j++; if (j == m2 && m2 < 4096) c[m2] = v, many[m2++] = 0; if (j < m2 && ++many[j] > top) top = many[j]; all2++; }
            if (all2 && top * 10 > all2 * 3 && m2 >= 40) { shown = t - t0; fprintf(stderr, "ground %d of %d, %d colours; ", top, all2, m2); break; } continue; }
        for (int y = 0; y < h; y += 4) for (int x = 0; x < w; x += 4) { const unsigned char *q = (unsigned char *)bits + 4 * ((size_t)y * w + x); int R = q[2], G = q[1], B = q[0];
            if (abs(R - r) < 6 && abs(G - g) < 6 && abs(B - b) < 6) k++; }
        if (k > 100) { shown = t - t0; break; }
        Sleep(5);
    }
    EnumWindows(window, (LPARAM)job);
    if (shown < 0 && r >= 0) {   // what is on the screen instead: the colours that are seen most
        static struct { unsigned c; int n; } all[4096]; int m = 0; for (int y = 0; y < h; y += 4) for (int x = 0; x < w; x += 4) { unsigned c = ((unsigned *)bits)[(size_t)y * w + x] & 0xFFFFFF; int j = 0; while (j < m && all[j].c != c) j++; if (j == m) { if (m == 4096) continue; all[m++].c = c; } all[j].n++; }
        for (int k = 0; k < 14; k++) { int b = 0; for (int j = 1; j < m; j++) if (all[j].n > all[b].n) b = j; if (m) { fprintf(stderr, "%06x %d; ", all[b].c, all[b].n); all[b].n = 0; } } fprintf(stderr, "of %d colours\n", m);
    }
    if (now() - t0 < 8000) Sleep((DWORD)(8000 - (now() - t0)));
    if (c0 < 0) c0 = busy(job);
    { char *late = getenv("REST_FROM"); double at = late ? atof(late) : 0; if (now() - t0 < at) Sleep((DWORD)(at - (now() - t0))); }   // ms after the start
    double c1 = busy(job), k0 = woken(job); each(job, NULL); Sleep(5000); double wakes = woken(job) - k0, rest = busy(job) - c1, own = 0, set = 0; char room[4096]; JOBOBJECT_BASIC_PROCESS_ID_LIST *l = (void *)room;
    each(job, "woken ");
    if (QueryInformationJobObject(job, JobObjectBasicProcessIdList, l, sizeof room, NULL)) for (DWORD k = 0; k < l->NumberOfProcessIdsInList; k++) {
        HANDLE q = OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION | PROCESS_VM_READ, FALSE, (DWORD)l->ProcessIdList[k]); struct { PROCESS_MEMORY_COUNTERS_EX c; SIZE_T private_set; ULONG64 shared; } x = { 0 };
        if (q && GetProcessMemoryInfo(q, (void *)&x, sizeof x)) { own += (double)x.c.PrivateUsage; set += (double)x.private_set; } if (q) CloseHandle(q); }
    printf("%.0f %.0f %.0f %.1f %.1f %.0f\n", shown, c0, rest, own / 1048576, set / 1048576, wakes); TerminateJobObject(job, 0); return shown < 0; }

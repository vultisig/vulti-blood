// rings.exe APP.EXE [card]      whether the rings of the first page move while the window can be seen, stand while it is minimised, and go on after (decision 92; windows/ui_shell/c/system.c,
// vw_sight), and never move where Windows' own animations are off. `card`: this PC has a graphics card, and they never end; without the word it has none, the processor draws, and they set
// off as a page is arrived at and rest (App.window_frames), so that a page that is only come back to is there, whole and at rest. Told by two pictures of the window, 0.7 s apart (or up to 6 s, where the processor draws them), and by the processor
// time in 5 s. For an account whose app has no vault. Windows' setting for animations is put on, then off, and as it was at the end.
#include <windows.h>
#include <stdio.h>
#include <stdlib.h>
#include <stdbool.h>
static int g_good, g_bad; static HANDLE g_job; static HWND g_w;
static void is(bool yes, const char *what) { if (yes) g_good++; else g_bad++; printf("%s %s\n", yes ? "ok  " : "FAIL", what); fflush(stdout); }
static double busy(void) { JOBOBJECT_BASIC_ACCOUNTING_INFORMATION a; if (!QueryInformationJobObject(g_job, JobObjectBasicAccountingInformation, &a, sizeof(a), NULL)) return -1; return (double)(a.TotalUserTime.QuadPart + a.TotalKernelTime.QuadPart) / 10000.0; }
static double cost(void) { double a = busy(); Sleep(5000); return busy() - a; }
static BOOL CALLBACK find(HWND h, LPARAM l) { (void)l; DWORD id = 0; BOOL in = FALSE; RECT r; if (!IsWindowVisible(h) || !GetWindowRect(h, &r) || r.right - r.left < 200 || r.bottom - r.top < 200) return TRUE;
    GetWindowThreadProcessId(h, &id); HANDLE p = OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, FALSE, id); if (p) { IsProcessInJob(p, g_job, &in); CloseHandle(p); } if (in) g_w = h; return !in; }
static unsigned *shot(RECT r) {
    int w = r.right - r.left, h = r.bottom - r.top; HDC s = GetDC(NULL), m = CreateCompatibleDC(s); void *bits = NULL; BITMAPINFO i = { .bmiHeader = { sizeof(BITMAPINFOHEADER), w, -h, 1, 32, BI_RGB } };
    HBITMAP d = CreateDIBSection(s, &i, DIB_RGB_COLORS, &bits, NULL, 0); unsigned *o = malloc((size_t)w * h * 4); HGDIOBJ was = SelectObject(m, d); BitBlt(m, 0, 0, w, h, s, r.left, r.top, SRCCOPY); GdiFlush(); memcpy(o, bits, (size_t)w * h * 4);
    SelectObject(m, was); DeleteObject(d); DeleteDC(m); ReleaseDC(NULL, s); return o; }
// How many points of the window are not as they were 0.7 s before; `many`: how many colours it has, for a page that is not there moves nothing either.
static int moved(int *many) {
    RECT r; POINT o = { 0, 0 }; GetClientRect(g_w, &r); ClientToScreen(g_w, &o); OffsetRect(&r, o.x, o.y); r.top += 40; r.right = min(r.right, GetSystemMetrics(SM_CXSCREEN)); r.bottom = min(r.bottom, GetSystemMetrics(SM_CYSCREEN)); r.left = max(r.left, 0); r.top = max(r.top, 0);
    size_t n = (size_t)(r.right - r.left) * (r.bottom - r.top); unsigned *a = shot(r), *b = NULL; for (int i = 0; i < 8; i++) { Sleep(700); free(b); b = shot(r); if (memcmp(a, b, n * 4)) break; } int k = 0; static unsigned char seen[1 << 15]; memset(seen, 0, sizeof seen); *many = 0;
    for (size_t i = 0; i < n; i++) { if ((a[i] ^ b[i]) & 0xFFFFFF) k++; unsigned c = (b[i] >> 3 & 31) | (b[i] >> 11 & 31) << 5 | (b[i] >> 19 & 31) << 10; if (!seen[c]) { seen[c] = 1; ++*many; } } free(a); free(b); return k; }
static bool start(const char *app) {
    STARTUPINFOA si = { sizeof si }; PROCESS_INFORMATION p; char line[1024]; snprintf(line, sizeof line, "\"%s\"", app); g_w = NULL; g_job = CreateJobObjectW(NULL, NULL);
    if (!CreateProcessA(NULL, line, NULL, NULL, FALSE, CREATE_SUSPENDED, NULL, NULL, &si, &p)) return false; AssignProcessToJobObject(g_job, p.hProcess); ResumeThread(p.hThread);
    for (int i = 0; i < 300 && !g_w; i++) { Sleep(100); EnumWindows(find, 0); } if (!g_w) return false;
    // The start itself, and the network's search for a relay, are over by then.
    Sleep(20000); SetForegroundWindow(g_w); Sleep(500); return true; }
static void stop(void) { TerminateJobObject(g_job, 0); CloseHandle(g_job); Sleep(1500); }
static void animations(BOOL on) { SystemParametersInfoW(SPI_SETCLIENTAREAANIMATION, 0, (PVOID)(INT_PTR)on, SPIF_SENDCHANGE); Sleep(300); }
int main(int n, char **a) {
    if (n < 2) return 2; SetProcessDPIAware(); BOOL was = TRUE; SystemParametersInfoW(SPI_GETCLIENTAREAANIMATION, 0, &was, 0);
    HWND term = FindWindowW(L"CASCADIA_HOSTING_WINDOW_CLASS", NULL); if (term) ShowWindow(term, SW_MINIMIZE); if (GetConsoleWindow()) ShowWindow(GetConsoleWindow(), SW_MINIMIZE);
    animations(TRUE); int c = 0, k; double seen = 0, hidden = 0, after = 0;
    bool card = n > 2 && !strcmp(a[2], "card");
    if (start(a[1])) {
        if (card) { k = moved(&c); seen = cost(); printf("     seen: %d points other, %d colours, %.0f ms of a processor in 5 s\n", k, c, seen); is(c > 20 && k > 100, "the rings move while the window can be seen"); }
        else { Sleep(4000); seen = cost(); k = moved(&c); printf("     seen, long after the start: %d points other, %d colours, %.0f ms of a processor in 5 s\n", k, c, seen); is(c > 20 && k < 100 && seen < 150, "the processor draws: the rings have come to rest"); }
        ShowWindow(g_w, SW_MINIMIZE); Sleep(2500); hidden = cost(); printf("     minimised: %.0f ms\n", hidden); is(IsIconic(g_w) && hidden < 150, "minimised, nothing is drawn");
        double b0 = busy(); ShowWindow(g_w, SW_RESTORE); SetForegroundWindow(g_w); Sleep(card ? 4000 : 400); k = moved(&c); printf("     there again: %d points, %d colours, %.0f ms until then\n", k, c, busy() - b0); is(c > 20 && (k > 100) == card, card ? "there again, they go on" : "there again, the page is whole and rests");
        if (!card) { Sleep(6000); after = cost(); printf("     and then: %.0f ms\n", after); is(after < 150, "and costs nothing"); }
        ShowWindow(g_w, SW_MINIMIZE); Sleep(2500); hidden = cost(); printf("     minimised once more: %.0f ms\n", hidden); is(hidden < 150, "minimised once more, nothing is drawn"); stop();
    } else is(false, "the app shows a window");
    animations(FALSE);
    if (start(a[1])) { k = moved(&c); double still = cost(); printf("     without animations: %d points, %d colours, %.0f ms\n", k, c, still); is(c > 20 && k < 100, "where Windows' animations are off they stand"); stop(); } else is(false, "the app shows a window without animations");
    animations(was); printf("%d good, %d bad\n", g_good, g_bad); return g_bad > 0; }

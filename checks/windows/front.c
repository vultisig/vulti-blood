// front.exe      whether a question that waits brings the window to the front (vw_to_front, windows/ui_shell/c/system.c) from behind another program's that the person
// works in, and out of the task bar: seen over the other one, no longer above all after that, so that the other one can cover it again. Who has the keyboard is
// Windows' to say and only told here. `front.exe other`: that other program.
#include "system.c"
#include <stdio.h>
static int g_good, g_bad;
static void is(bool yes, const char *what) { if (yes) g_good++; else g_bad++; printf("%s %s\n", yes ? "ok  " : "FAIL", what); fflush(stdout); }
static void turns(int ms) { DWORD end = GetTickCount() + (DWORD)ms; MSG m; do { while (PeekMessageW(&m, NULL, 0, 0, PM_REMOVE)) DispatchMessageW(&m); Sleep(10); } while ((int)(end - GetTickCount()) > 0); }
static HWND window(const wchar_t *class, const wchar_t *title, int x, int y, int w, int h) {
    WNDCLASSW c = { .lpfnWndProc = DefWindowProcW, .hInstance = GetModuleHandleW(NULL), .lpszClassName = class, .hbrBackground = (HBRUSH)(COLOR_WINDOW + 1) }; RegisterClassW(&c);
    return CreateWindowExW(0, class, title, WS_OVERLAPPEDWINDOW | WS_VISIBLE, x, y, w, h, NULL, NULL, c.hInstance, NULL);
}
static bool seen(HWND w) { RECT r; if (IsIconic(w) || !GetWindowRect(w, &r)) return false; POINT p = { (r.left + r.right) / 2, (r.top + r.bottom) / 2 }; return GetAncestor(WindowFromPoint(p), GA_ROOT) == w; }
static bool above_all(HWND w) { return GetWindowLongPtrW(w, GWL_EXSTYLE) & WS_EX_TOPMOST; }
int main(int n, char **a) {
    if (n > 1) { HWND w = window(L"Other", L"Other", 0, 0, 900, 700); SetForegroundWindow(w); turns(60000); return 0; }
    HWND w = window(L"BloodUiWindowClass", L"Vulti", 100, 100, 500, 400); turns(500);
    wchar_t me[700]; GetModuleFileNameW(NULL, me, 600); wchar_t line[720]; swprintf(line, 720, L"\"%ls\" other", me);
    STARTUPINFOW si = { .cb = sizeof si }; PROCESS_INFORMATION p; if (!CreateProcessW(NULL, line, NULL, NULL, FALSE, 0, NULL, NULL, &si, &p)) return 2;
    HWND o = NULL; for (int i = 0; i < 100 && !(o = FindWindowW(L"Other", L"Other")); i++) turns(100); turns(1000);
    for (int min = 0; min < 2 && o; min++) {
        if (min) { ShowWindow(w, SW_MINIMIZE); turns(500); }
        SetWindowPos(o, HWND_TOP, 0, 0, 0, 0, SWP_NOMOVE | SWP_NOSIZE); turns(300);
        bool hid = !seen(w); vw_to_front(); turns(1000);
        is(hid && seen(w), min ? "minimised: in front of the other program's" : "behind the other program's: in front of it");
        is(!above_all(w), "it does not stay above all"); printf("     the keyboard is %s\n", GetForegroundWindow() == w ? "its" : "the other's"); fflush(stdout);
    }
    is(o != NULL, "the other program was there"); TerminateProcess(p.hProcess, 0); printf("front: %d good, %d bad\n", g_good, g_bad); return g_bad != 0;
}

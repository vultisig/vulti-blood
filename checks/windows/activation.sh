#!/bin/bash
# Synthetic Win32 window list. Run on Linux without a desktop or Wine.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
t=$(mktemp -d)
trap 'rm -r "$t"' EXIT
cat > "$t/test.c" <<'C'
#include <assert.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdlib.h>
#include <wchar.h>
typedef unsigned DWORD;
typedef struct { const wchar_t *class, *title; DWORD pid; } Window, *HWND;
typedef DWORD HANDLE;
enum { TRUE = 1, FALSE = 0, PROCESS_QUERY_LIMITED_INFORMATION = 4096, CSTR_EQUAL = 2, SW_RESTORE = 9 };
static HWND foreground, restored;
static unsigned opened, closed;
static DWORD GetCurrentProcessId(void) { return 7; }
static HANDLE GetCurrentProcess(void) { return 7; }
static HANDLE OpenProcess(int flags, int inherit, DWORD pid) {
    assert(flags == PROCESS_QUERY_LIMITED_INFORMATION && !inherit);
    if (pid == 4) return 0;
    opened++; return pid;
}
static void CloseHandle(HANDLE h) { assert(h); closed++; }
static int QueryFullProcessImageNameW(HANDLE h, int flags, wchar_t *out, DWORD *n) {
    assert(!flags && *n >= 16);
    if (h == 5) return 0;
    wcscpy(out, h < 6 ? L"C:/Other/a.exe" : L"C:/Vulti/a.exe");
    *n = wcslen(out); return 1;
}
static int CompareStringOrdinal(wchar_t *a, int n, wchar_t *b, int m, int ignore_case) {
    assert(ignore_case && n == m); return wcsncmp(a,b,n) == 0 ? CSTR_EQUAL : 1;
}
static DWORD GetWindowThreadProcessId(HWND w, DWORD *pid) { *pid = w->pid; return *pid; }
static int IsIconic(HWND w) { return w->pid == 7; }
static void ShowWindow(HWND w, int mode) { assert(mode == SW_RESTORE); restored = w; }
static void SetForegroundWindow(HWND w) { foreground = w; }
static Window windows[] = {
    {L"Browser", L"Vulti", 1}, {L"BloodUiWindowClass", L"About", 7},
    {L"BloodUiWindowClass", L"Vulti", 3}, {L"BloodUiWindowClass", L"Vulti", 4},
    {L"BloodUiWindowClass", L"Vulti", 5}, {L"BloodUiWindowClass", L"Vulti", 6},
    {L"BloodUiWindowClass", L"Vulti", 7}
};
static unsigned count;
static HWND FindWindowExW(HWND parent, HWND prev, const wchar_t *class, const wchar_t *title) {
    assert(!parent && class && title);
    for (HWND w = prev ? prev + 1 : windows; w < windows + count; w++)
        if (!wcscmp(w->class, class) && !wcscmp(w->title, title)) return w;
    return NULL;
}
C
sed -n '/^static bool same_program(/,/^static void bring_window(/p; /^static void bring_window(/,/^}/ { /^static void bring_window(/!p; }' \
  "${SOURCE:-$here/../../windows/ui_shell/c/system.c}" >> "$t/test.c"
cat >> "$t/test.c" <<'C'
int main(void) {
    count = 5;
    assert(!vw_main_window());
    count = 6;
    assert(vw_main_window() == (uintptr_t)&windows[5]);
    bring_window();
    assert(!foreground && !restored);
    count = 7;
    bring_window();
    assert(foreground == &windows[6] && restored == foreground);
    assert(opened && opened == closed);
}
C
"${CC:-cc}" -std=c17 -Wall -Wextra -Werror -O2 "$t/test.c" -o "$t/activate"
"$t/activate"
echo "Windows activation routing passed"

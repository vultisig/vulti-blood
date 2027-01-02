#!/bin/bash
# Synthetic Win32 window list: which window is brought to the front, and when nobody can see it (vw_hidden). Run on Linux without a desktop or Wine.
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
static DWORD cloak; static int is_shown, no_dwm, locked, desks;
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
static int IsIconic(HWND w) { return w->pid == 7 && !is_shown; }
// Another virtual desktop cloaks a window; at the lock and before a question for rights the desktop that has the input is not this program's to open.
typedef void *HDESK;
enum { DWMWA_CLOAKED = 14, DESKTOP_READOBJECTS = 1 };
#define SUCCEEDED(h) ((h) >= 0)
static int DwmGetWindowAttribute(HWND w, int what, void *to, DWORD n) { assert(w && what == DWMWA_CLOAKED && n == sizeof(DWORD)); *(DWORD *)to = cloak; return no_dwm ? -1 : 0; }
static HDESK OpenInputDesktop(DWORD how, int inherit, DWORD rights) { assert(!how && !inherit && rights == DESKTOP_READOBJECTS); if (locked) return NULL; desks++; return &desks; }
static void CloseDesktop(HDESK d) { assert(d == &desks); desks--; }
static void ShowWindow(HWND w, int mode) { assert(mode == SW_RESTORE); restored = w; }
static void SetForegroundWindow(HWND w) { foreground = w; }
// Above all others for a moment, moved by nothing, and given the keyboard in between.
enum { HWND_TOPMOST = -1, HWND_NOTOPMOST = -2, SWP_NOSIZE = 1, SWP_NOMOVE = 2, SWP_NOACTIVATE = 16 };
typedef unsigned UINT;
static HWND topmost, lowered;
static void SetWindowPos(HWND w, int after, int x, int y, int width, int height, UINT how) {
    assert(w && !x && !y && !width && !height && how == (SWP_NOSIZE | SWP_NOMOVE | SWP_NOACTIVATE));
    if (after == HWND_TOPMOST) { assert(!foreground && !topmost); topmost = w; } else { assert(after == HWND_NOTOPMOST && topmost == w && foreground == w); topmost = NULL; lowered = w; }
}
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
sed -n '/^static bool same_program(/,/^static void bring_window(/p; /^static void bring_window(/,/^}/ { /^static void bring_window(/!p; }; /^void vw_to_front(/,/^}/p' \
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
    // Before there is a window it counts as seen; the window is looked for until it is there.
    count = 6; assert(!vw_hidden());
    count = 7; assert(vw_hidden());                                     // minimised
    // For a question that waits: out of the task bar and over the others, this program's own window alone.
    foreground = restored = NULL; count = 6; vw_to_front(); assert(!foreground && !restored && !lowered);
    count = 7; vw_to_front(); assert(foreground == &windows[6] && restored == foreground && lowered == foreground && !topmost);
    is_shown = 1; foreground = restored = lowered = NULL; vw_to_front(); assert(foreground && !restored && lowered == foreground); is_shown = 0;
    is_shown = 1; assert(!vw_hidden());
    cloak = 2; assert(vw_hidden()); no_dwm = 1; assert(!vw_hidden());   // on another desktop; Windows does not say
    no_dwm = 0; cloak = 0; locked = 1; assert(vw_hidden());             // the lock
    locked = 0; assert(!vw_hidden() && !desks);
    count = 6; assert(!vw_hidden());                // its window went, and there is no other yet
}
C
"${CC:-cc}" -std=c17 -Wall -Wextra -Werror -O2 "$t/test.c" -o "$t/activate"
"$t/activate"
echo "Windows activation routing passed"

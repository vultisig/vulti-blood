#!/bin/bash
# Synthetic Windows App Paths. No browser, registry, or Windows session needed.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
t=$(mktemp -d)
trap 'rm -r "$t"' EXIT
ulimit -c 0
cat >"$t/test.c" <<'C'
#include <assert.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdlib.h>
#include <wchar.h>
typedef unsigned DWORD;
typedef intptr_t INT_PTR;
enum { HKEY_CURRENT_USER, HKEY_LOCAL_MACHINE, RRF_RT_REG_SZ = 2, RRF_RT_REG_EXPAND_SZ = 4, SW_SHOWNORMAL = 1, FILE_ATTRIBUTE_DIRECTORY = 16 };
#define INVALID_FILE_ATTRIBUTES ((DWORD)-1)
#define lstrlenW wcslen
#define wcscpy_s(d, n, s) wcscpy(d, s)
#define wcscat_s(d, n, s) wcscat(d, s)
static const wchar_t *entries[2];
static const wchar_t *expected;
static unsigned reads, launches;
static bool launch_ok;
static wchar_t *wide(const uint8_t *s, uint64_t n) {
    wchar_t *w = calloc(n + 1, sizeof(*w));
    assert(w);
    for (uint64_t i = 0; i < n; i++) w[i] = s[i];
    return w;
}
static int RegGetValueW(int root, const wchar_t *key, void *name, int flags, void *type, wchar_t *path, DWORD *room) {
    assert(root == (reads ? HKEY_LOCAL_MACHINE : HKEY_CURRENT_USER) && ++reads <= 2);
    assert(!wcscmp(key, L"SOFTWARE\\Microsoft\\Windows\\CurrentVersion\\App Paths\\chrome.exe"));
    assert(!name && flags == (RRF_RT_REG_SZ | RRF_RT_REG_EXPAND_SZ) && !type);
    if (!entries[root]) return 2;
    size_t needed = (wcslen(entries[root]) + 1) * sizeof(*path);
    assert(*room >= needed);
    wcscpy(path, entries[root]); *room = (DWORD)needed; return 0;
}
static void PathUnquoteSpacesW(wchar_t *path) {
    size_t n = wcslen(path);
    if (n >= 2 && path[0] == '"' && path[n-1] == '"') {
        wmemmove(path, path + 1, n - 2); path[n - 2] = 0;
    }
}
static DWORD GetFileAttributesW(const wchar_t *path) {
    if (!wcscmp(path, L"dir")) return FILE_ATTRIBUTE_DIRECTORY | 1;
    if (!wcscmp(path, L"user") || !wcscmp(path, L"machine path")) return 32;
    return INVALID_FILE_ATTRIBUTES;
}
static INT_PTR ShellExecuteW(void *window, const wchar_t *verb, const wchar_t *path, const wchar_t *page, void *cwd, int mode) {
    assert(expected && !wcscmp(expected, path) && !wcscmp(page, L"chrome://extensions"));
    assert(!window && !wcscmp(verb, L"open") && !cwd && mode == SW_SHOWNORMAL);
    launches++;
    return launch_ok ? 33 : 31;
}
C
sed -n '/^int32_t vw_browser(/,/^}/p' "${SOURCE:-$here/../../windows/ui_shell/c/system.c}" >>"$t/test.c"
cat >>"$t/test.c" <<'C'
static void check(const wchar_t *user, const wchar_t *machine, const wchar_t *first, unsigned count) {
    entries[0] = user; entries[1] = machine; expected = first;
    const uint8_t exe[] = "chrome.exe", page[] = "chrome://extensions";
    for (unsigned i = 0; i < 3; i++) {
        reads = launches = 0; launch_ok = i == 1;
        int result = vw_browser(exe, sizeof(exe)-1, page, i ? sizeof(page)-1 : 0);
        assert(reads == count && launches == (unsigned)(i && first));
        assert(result == (first && (!i || launch_ok)));
    }
}
int main(void) {
    const wchar_t *system_path = L"\"machine path\"";
    check(L"user", system_path, L"user", 1);
    check(NULL, system_path, L"machine path", 2);
    check(L"", system_path, L"machine path", 2);
    check(L"gone", system_path, L"machine path", 2);
    check(L"dir", system_path, L"machine path", 2);
    check(L"gone", L"dir", NULL, 2);
    check(NULL, NULL, NULL, 2);
    return 0;
}
C
"${CC:-cc}" -std=c17 -Wall -Wextra -Werror "$t/test.c" -o "$t/test"
"$t/test"
echo "Windows browser detection, launch and launch failure passed for seven registry layouts"

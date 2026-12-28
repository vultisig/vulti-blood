// Join a Wi-Fi network, by the calls of the released app (WindowsWifi.kt), in its order, for windows/ui_shell/wifi_win.blood, which writes the profile. SECRET: the
// password is in it. Windows Server and some PCs have no WLAN service: its library is taken when it is asked for.
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <wlanapi.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

enum { JOINED = 0, NOT_HERE = 1, NO_ADAPTER = 2, NOT_ADDED = 3, NOT_CONNECTED = 4, NOT_IN_TIME = 5, WAIT_MS = 20000 };
static struct {
    DWORD (WINAPI *open)(DWORD, PVOID, PDWORD, PHANDLE); DWORD (WINAPI *close)(HANDLE, PVOID); DWORD (WINAPI *adapters)(HANDLE, PVOID, PWLAN_INTERFACE_INFO_LIST *); VOID (WINAPI *free)(PVOID);
    DWORD (WINAPI *add)(HANDLE, const GUID *, DWORD, LPCWSTR, LPCWSTR, BOOL, PVOID, DWORD *); DWORD (WINAPI *connect)(HANDLE, const GUID *, const PWLAN_CONNECTION_PARAMETERS, PVOID);
    DWORD (WINAPI *ask)(HANDLE, const GUID *, WLAN_INTF_OPCODE, PVOID, PDWORD, PVOID *, PWLAN_OPCODE_VALUE_TYPE);
} wlan;
static bool named(void) {
    HMODULE m = LoadLibraryExW(L"wlanapi.dll", NULL, LOAD_LIBRARY_SEARCH_SYSTEM32); if (!m) return false;
#define NAME(at, what) (*(FARPROC *)&wlan.at = GetProcAddress(m, what))
    return NAME(open, "WlanOpenHandle") && NAME(close, "WlanCloseHandle") && NAME(adapters, "WlanEnumInterfaces") && NAME(free, "WlanFreeMemory") && NAME(add, "WlanSetProfile") && NAME(connect, "WlanConnect") && NAME(ask, "WlanQueryInterface");
}
static wchar_t *wide(const uint8_t *s, uint64_t n, size_t *room) {
    int k = n && n < 65536 ? MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, (const char *)s, (int)n, NULL, 0) : 0; *room = ((size_t)k + 1u) * sizeof(wchar_t);
    wchar_t *w = k > 0 ? calloc(1, *room) : NULL; if (w) MultiByteToWideChar(CP_UTF8, 0, (const char *)s, (int)n, w, k); return w;
}
static bool is_on(HANDLE h, const GUID *g, const wchar_t *name) {
    DWORD n = 0; WLAN_CONNECTION_ATTRIBUTES *a = NULL; if (wlan.ask(h, g, wlan_intf_opcode_current_connection, NULL, &n, (PVOID *)&a, NULL) || !a) return false;
    bool ok = a->isState == wlan_interface_state_connected && !wcscmp(a->strProfileName, name); wlan.free(a); return ok;
}
static int32_t join_on(HANDLE h, const GUID *g, const wchar_t *name, const wchar_t *xml, int32_t *detail) {
    DWORD why = 0; if (wlan.add(h, g, 0, xml, NULL, TRUE, NULL, &why)) { *detail = (int32_t)why; return NOT_ADDED; }   // over an older one: the password may have changed
    WLAN_CONNECTION_PARAMETERS p = { .wlanConnectionMode = wlan_connection_mode_profile, .strProfile = name, .dot11BssType = dot11_BSS_type_infrastructure };
    if ((why = wlan.connect(h, g, &p, NULL))) { *detail = (int32_t)why; return NOT_CONNECTED; }
    for (ULONGLONG end = GetTickCount64() + WAIT_MS; GetTickCount64() < end;) { Sleep(500); if (is_on(h, g, name)) return JOINED; }
    return NOT_IN_TIME;
}
// Waits, up to 20 seconds for each adapter. `*detail`: what Windows said.
int32_t vw_wifi(const uint8_t *ssid, uint64_t n, const uint8_t *xml, uint64_t xn, int32_t *detail, uint64_t one) {
    if (one != 1) return NOT_HERE; *detail = 0; if (!named()) return NOT_HERE; HANDLE h = NULL; DWORD v = 0, rc = wlan.open(2, NULL, &v, &h); if (rc) { *detail = (int32_t)rc; return NOT_HERE; }
    size_t a = 0, b = 0; wchar_t *name = wide(ssid, n, &a), *x = wide(xml, xn, &b); WLAN_INTERFACE_INFO_LIST *all = NULL; int32_t r = NO_ADAPTER;
    if (!name || !x) r = NOT_ADDED; else if ((rc = wlan.adapters(h, NULL, &all))) { *detail = (int32_t)rc; r = NOT_HERE; } else for (DWORD i = 0; i < all->dwNumberOfItems && r != JOINED; i++) r = join_on(h, &all->InterfaceInfo[i].InterfaceGuid, name, x, detail);
    if (all) wlan.free(all); free(name); if (x) { SecureZeroMemory(x, b); free(x); } wlan.close(h, NULL); return r;
}
// Whether Join is to be offered: there is an adapter.
int32_t vw_has_wifi(void) { HANDLE h = NULL; DWORD v = 0; WLAN_INTERFACE_INFO_LIST *all = NULL; if (!named() || wlan.open(2, NULL, &v, &h)) return 0; int32_t r = !wlan.adapters(h, NULL, &all) && all && all->dwNumberOfItems > 0; if (all) wlan.free(all); wlan.close(h, NULL); return r; }

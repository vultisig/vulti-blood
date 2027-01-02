// What the app asks of Windows that needs COM, a message loop or UTF-16: windows/ui_shell/host_win.blood and watched.blood call it. Nothing here decides
// anything and nothing here sees a secret: links, names, dates, the paths that a person chose, and that the session locks.
#define WIN32_LEAN_AND_MEAN
#define NOMINMAX
#define UNICODE
#define COBJMACROS
#define SECURITY_WIN32
#include <windows.h>
#include <dwmapi.h>
#include <objbase.h>
#include <security.h>
#include <shellapi.h>
#include <shlobj.h>
#include <shlwapi.h>
#include <shobjidl.h>
#include <wtsapi32.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdlib.h>

static wchar_t *wide(const uint8_t *s, uint64_t n) {
    if (n > 65536u) return NULL;
    int need = n ? MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, (const char *)s, (int)n, NULL, 0) : 0;
    if (n && need <= 0) return NULL;
    wchar_t *w = calloc((size_t)need + 1u, sizeof(*w));
    if (w && n) MultiByteToWideChar(CP_UTF8, 0, (const char *)s, (int)n, w, need);
    return w;
}
static int64_t utf8(const wchar_t *w, uint8_t *out, uint64_t cap) {
    int n = WideCharToMultiByte(CP_UTF8, 0, w, -1, NULL, 0, NULL, NULL);
    if (n <= 0 || (uint64_t)n > cap) return -1;
    return WideCharToMultiByte(CP_UTF8, 0, w, -1, (char *)out, n, NULL, NULL) - 1;
}

// `at`: Unix time. False: Windows has no such moment.
static bool moment(int64_t at, SYSTEMTIME *local) {
    if (at < -11644473600ll || at > 200000000000ll) return false;
    ULARGE_INTEGER t = { .QuadPart = (ULONGLONG)(at + 11644473600ll) * 10000000ull };
    FILETIME f = { t.LowPart, t.HighPart }; SYSTEMTIME utc;
    return FileTimeToSystemTime(&f, &utc) && SystemTimeToTzSpecificLocalTime(NULL, &utc, local);
}

enum { OPEN = 1, REVEAL, DAY, DAY_TIME, TIME, DAY_NUMBER, BYTES, NUMBER, DEVICE, PERSON, TONGUE, BOOT, TRASH, EXE_VERSION };

// One question and its answer in UTF-8: how long it is, or -1. `a`: a number of the question's.
int64_t vw_say(uint32_t what, const uint8_t *text, uint64_t n, int64_t a, uint8_t *out, uint64_t cap) {
    // The running image's version resource is binary. The module owns its memory.
    if (what == EXE_VERSION) {
        HRSRC id = FindResourceW(NULL, MAKEINTRESOURCEW(1), RT_VERSION);
        DWORD size = id ? SizeofResource(NULL, id) : 0;
        if (!size || size > cap || !out) return -1;
        HGLOBAL resource = LoadResource(NULL, id);
        const void *data = resource ? LockResource(resource) : NULL;
        if (!data) return -1;
        memcpy(out, data, size);
        return size;
    }
    wchar_t *t = wide(text, n), b[600]; int64_t r = -1; SYSTEMTIME s;
    if (!t) return -1;
    switch (what) {
    case OPEN:   // the caller has checked what it is
        r = (INT_PTR)ShellExecuteW(NULL, L"open", t, NULL, NULL, SW_SHOWNORMAL) > 32 ? 0 : -1; break;
    case REVEAL: {
        for (wchar_t *p = t; *p; p++) if (*p == L'/') *p = L'\\';
        HRESULT com = CoInitializeEx(NULL, COINIT_APARTMENTTHREADED);
        PIDLIST_ABSOLUTE id = ILCreateFromPathW(t);
        if (id) { r = SUCCEEDED(SHOpenFolderAndSelectItems(id, 0, NULL, 0)) ? 0 : -1; ILFree(id); }
        if (SUCCEEDED(com)) CoUninitialize();
        break; }
    case DAY: case DAY_TIME: case TIME: {
        if (!moment(a, &s)) break;
        int at = what == TIME ? 1 : GetDateFormatEx(LOCALE_NAME_USER_DEFAULT, DATE_SHORTDATE, &s, NULL, b, 200, NULL);
        if (!at) break;
        if (what == DAY_TIME) b[at - 1] = L' ';
        if (what != DAY && !GetTimeFormatEx(LOCALE_NAME_USER_DEFAULT, TIME_NOSECONDS, &s, NULL, b + (what == TIME ? 0 : at), 200)) break;
        r = utf8(b, out, cap); break; }
    case DAY_NUMBER: {   // days since 1601 here, to tell today from yesterday
        FILETIME f; if (!moment(a, &s) || !SystemTimeToFileTime(&s, &f)) break;
        ULARGE_INTEGER u = { .LowPart = f.dwLowDateTime, .HighPart = f.dwHighDateTime };
        r = (int64_t)(u.QuadPart / 864000000000ull); break; }
    case BYTES: if (SUCCEEDED(StrFormatByteSizeEx((ULONGLONG)a, SFBS_FLAGS_ROUND_TO_NEAREST_DISPLAYED_DIGIT, b, 200))) r = utf8(b, out, cap); break;
    case NUMBER: {   // `text`: the language, "" for the person's
        wchar_t d[32], dec[8] = L".", sep[8] = L",", grp[16] = L"3;0"; const wchar_t *l = *t ? t : LOCALE_NAME_USER_DEFAULT;
        _i64tow_s(a, d, 32, 10); GetLocaleInfoEx(l, LOCALE_SDECIMAL, dec, 8); GetLocaleInfoEx(l, LOCALE_STHOUSAND, sep, 8); GetLocaleInfoEx(l, LOCALE_SGROUPING, grp, 16);
        NUMBERFMTW f = { 0, 1, grp[0] == L'3' && grp[1] == L';' && grp[2] == L'2' ? 32u : 3u, dec, sep, 1 };
        if (GetNumberFormatEx(l, 0, d, &f, b, 200)) r = utf8(b, out, cap); break; }
    case DEVICE: { DWORD k = 300; if (GetComputerNameExW(ComputerNameDnsHostname, b, &k)) r = utf8(b, out, cap); break; }
    case PERSON: { ULONG k = 300; if (!GetUserNameExW(NameDisplay, b, &k) || !k || !b[0]) { DWORD j = 300; if (!GetUserNameW(b, &j)) break; } r = utf8(b, out, cap); break; }
    case TONGUE: {   // the program's folder, then the person's languages, best first, a line for each
        DWORD k = GetModuleFileNameW(NULL, b, 600); if (!k || k >= 600) break;
        while (k && b[k - 1] != L'\\') k--;
        if (k) k--;
        b[k] = 0; for (DWORD i = 0; i < k; i++) if (b[i] == L'\\') b[i] = L'/';
        int64_t at = utf8(b, out, cap); if (at < 0) break;
        ULONG many = 0, room = 600; if (!GetUserPreferredUILanguages(MUI_LANGUAGE_NAME, &many, b, &room)) { r = at; break; }
        for (const wchar_t *p = b; *p; p += lstrlenW(p) + 1) { if ((uint64_t)at + 1 >= cap) break; out[at] = '\n'; int64_t m = utf8(p, out + at + 1, cap - (uint64_t)at - 1); if (m < 0) break; at += 1 + m; }
        r = at; break; }
    case BOOT: r = (int64_t)GetTickCount64(); break;   // sleep counts, and no date changes it
    case TRASH: {
        size_t k = wcslen(t); wchar_t *two = calloc(k + 2, sizeof(*two)); if (!two) break;
        for (size_t i = 0; i < k; i++) two[i] = t[i] == L'/' ? L'\\' : t[i];
        // The desktop worker does not inherit the window's COM apartment.
        HRESULT com = CoInitializeEx(NULL, COINIT_APARTMENTTHREADED | COINIT_DISABLE_OLE1DDE);
        if (FAILED(com)) { free(two); break; }
        SHFILEOPSTRUCTW op = { .wFunc = FO_DELETE, .pFrom = two, .fFlags = FOF_ALLOWUNDO | FOF_NOCONFIRMATION | FOF_NOERRORUI | FOF_SILENT };
        r = SHFileOperationW(&op) == 0 && !op.fAnyOperationsAborted && GetFileAttributesW(two) == INVALID_FILE_ATTRIBUTES ? 0 : -1;
        CoUninitialize(); free(two); break; }
    }
    free(t); return r;
}

// ---- The browsers

// Whether the program `exe` is registered as an app here, for this account or for all; with `page` it is started with that. 1: yes.
int32_t vw_browser(const uint8_t *exe, uint64_t n, const uint8_t *page, uint64_t pn) {
    wchar_t *e = wide(exe, n), *g = wide(page, pn), key[200], path[600]; bool there = false; if (!e || !g || lstrlenW(e) > 60) { free(e); free(g); return 0; }
    wcscpy_s(key, 200, L"SOFTWARE\\Microsoft\\Windows\\CurrentVersion\\App Paths\\"); wcscat_s(key, 200, e);
    // An obsolete per-user entry can outlive its installation. Check each
    // path before choosing. A failed launch never starts a second browser.
    for (int i = 0; i < 2 && !there; i++) {
        DWORD k = sizeof(path);
        if (RegGetValueW(i ? HKEY_LOCAL_MACHINE : HKEY_CURRENT_USER, key, NULL, RRF_RT_REG_SZ | RRF_RT_REG_EXPAND_SZ, NULL, path, &k) || !*path) continue;
        PathUnquoteSpacesW(path);
        DWORD attrs = GetFileAttributesW(path);
        there = attrs != INVALID_FILE_ATTRIBUTES && !(attrs & FILE_ATTRIBUTE_DIRECTORY);
    }
    if (there && *g) there = (INT_PTR)ShellExecuteW(NULL, L"open", path, g, NULL, SW_SHOWNORMAL) > 32;
    free(e); free(g); return there;
}
// The key of this account's registry says `file`, unless it does. 1: it does.
int32_t vw_point(const uint8_t *key, uint64_t n, const uint8_t *file, uint64_t fn) {
    wchar_t *k = wide(key, n), *f = wide(file, fn), was[600]; DWORD m = sizeof(was); bool ok = k && f;
    if (ok && (RegGetValueW(HKEY_CURRENT_USER, k, NULL, RRF_RT_REG_SZ, NULL, was, &m) || wcscmp(was, f))) ok = !RegSetKeyValueW(HKEY_CURRENT_USER, k, NULL, REG_SZ, f, (DWORD)((wcslen(f) + 1) * sizeof(*f)));
    free(k); free(f); return ok;
}

// ---- The panels. Each on a thread of its own, since the window goes on drawing; the bell rings when the person has answered.

enum { ANY = 0, FOLDER, IMAGE, CSV, SAVE, PHOTOS };   // PHOTOS: several, each path on a line of its own
// Required even if the dialog otherwise has usable defaults. In particular,
// do not show it without the Recent files exclusion and save overwrite prompt.
static bool panel_options(IFileDialog *d, uint32_t kind) {
    FILEOPENDIALOGOPTIONS o = 0;
    if (FAILED(IFileDialog_GetOptions(d, &o))) return false;
    o |= FOS_FORCEFILESYSTEM | FOS_DONTADDTORECENT | FOS_NOCHANGEDIR;
    if (kind == FOLDER) o |= FOS_PICKFOLDERS;
    if (kind == PHOTOS) o |= FOS_ALLOWMULTISELECT;
    o |= kind == SAVE ? FOS_OVERWRITEPROMPT : FOS_FILEMUSTEXIST | FOS_PATHMUSTEXIST;
    return SUCCEEDED(IFileDialog_SetOptions(d, o));
}

// The paths of all that was chosen, or NULL. A partial list would make
// the app report that it received the entire selection.
static wchar_t *all_of(IFileDialog *d) {
    IFileOpenDialog *o = NULL; IShellItemArray *a = NULL; DWORD n = 0;
    wchar_t *r = NULL; size_t k = 0;
    bool ok = SUCCEEDED(IFileDialog_QueryInterface(d, &IID_IFileOpenDialog, (void **)&o)) && o
        && SUCCEEDED(IFileOpenDialog_GetResults(o, &a)) && a && SUCCEEDED(IShellItemArray_GetCount(a, &n));
    for (DWORD i = 0; ok && i < n; i++) {
        IShellItem *it = NULL; LPWSTR at = NULL;
        ok = SUCCEEDED(IShellItemArray_GetItemAt(a, i, &it)) && it
            && SUCCEEDED(IShellItem_GetDisplayName(it, SIGDN_FILESYSPATH, &at)) && at && *at && !wcspbrk(at, L"\r\n");
        if (ok) {
            size_t m = wcslen(at), max_chars = SIZE_MAX / sizeof(*r) - 2;
            wchar_t *x = k <= max_chars && m <= max_chars - k ? realloc(r, (k + m + 2) * sizeof(*r)) : NULL;
            if (!x) ok = false;
            else { r = x; if (k) r[k++] = L'\n'; memcpy(r + k, at, (m + 1) * sizeof(*r)); k += m; }
        }
        if (at) CoTaskMemFree(at);
        if (it) IShellItem_Release(it);
    }
    if (a) IShellItemArray_Release(a);
    if (o) IFileOpenDialog_Release(o);
    if (!ok) { free(r); return NULL; }
    return r;
}
typedef struct Panel { uint64_t ticket; uint32_t kind; wchar_t *title, *button, *name, *from; HWND owner; int32_t bell; int state; wchar_t *path; bool left; struct Panel *next; } Panel;
enum { WAITS = 0, CHOSEN, CANCELLED, BROKEN };
static SRWLOCK g_mu = SRWLOCK_INIT; static Panel *g_panels; static uint64_t g_ticket;
static void done(Panel *p) { free(p->title); free(p->button); free(p->name); free(p->from); free(p->path); free(p); }

// IFileDialog belongs to the STA that shows it. Check the Blood ticket
// from that thread's modal message loop and never call COM under g_mu.
static _Thread_local Panel *showing;
static _Thread_local IFileDialog *dialog;
static bool abandoned(Panel *p) {
    AcquireSRWLockShared(&g_mu); bool left = p->left; ReleaseSRWLockShared(&g_mu);
    return left;
}
static void CALLBACK check_panel(HWND h, UINT msg, UINT_PTR timer, DWORD at) {
    (void)h; (void)msg; (void)timer; (void)at;
    if (!showing || !abandoned(showing)) return;
    Panel *p = showing;
    showing = NULL;  // Close can pump messages too.
    if (FAILED(IFileDialog_Close(dialog, HRESULT_FROM_WIN32(ERROR_CANCELLED)))) showing = p;
}
static HRESULT modal(Panel *p, IFileDialog *d) {
    if (abandoned(p)) return HRESULT_FROM_WIN32(ERROR_CANCELLED);
    UINT_PTR timer = SetTimer(NULL, 0, 250, check_panel);
    if (!timer) return E_FAIL;
    showing = p; dialog = d;
    HRESULT result = IFileDialog_Show(d, p->owner);
    showing = NULL; dialog = NULL;
    KillTimer(NULL, timer);
    return result;
}

static DWORD WINAPI show(LPVOID arg) {
    Panel *p = arg; int state = BROKEN; wchar_t *path = NULL; IFileDialog *d = NULL;
    HRESULT com = CoInitializeEx(NULL, COINIT_APARTMENTTHREADED | COINIT_DISABLE_OLE1DDE);
    if (SUCCEEDED(com) && SUCCEEDED(CoCreateInstance(p->kind == SAVE ? &CLSID_FileSaveDialog : &CLSID_FileOpenDialog, NULL, CLSCTX_INPROC_SERVER, &IID_IFileDialog, (void **)&d)) && d) {
        bool ready = panel_options(d, p->kind);
        static const COMDLG_FILTERSPEC pictures[] = { { L"PNG, JPEG, GIF, BMP, WebP, HEIC, HEIF, TIFF", L"*.png;*.jpg;*.jpeg;*.jpe;*.jfif;*.gif;*.bmp;*.webp;*.heic;*.heif;*.tif;*.tiff" } }, tables[] = { { L"CSV", L"*.csv;*.txt" }, { L"*.*", L"*.*" } };
        if (p->kind == IMAGE || p->kind == PHOTOS) IFileDialog_SetFileTypes(d, 1, pictures);
        if (p->kind == CSV) IFileDialog_SetFileTypes(d, 2, tables);
        if (p->title && *p->title) IFileDialog_SetTitle(d, p->title);
        if (p->button && *p->button) IFileDialog_SetOkButtonLabel(d, p->button);
        if (p->name && *p->name) IFileDialog_SetFileName(d, p->name);
        if (p->from && *p->from) { IShellItem *f; for (wchar_t *c = p->from; *c; c++) if (*c == L'/') *c = L'\\'; if (SUCCEEDED(SHCreateItemFromParsingName(p->from, NULL, &IID_IShellItem, (void **)&f))) { IFileDialog_SetFolder(d, f); IShellItem_Release(f); } }
        HRESULT hr = ready ? modal(p, d) : E_FAIL; IShellItem *it = NULL; LPWSTR at = NULL;
        if (hr == HRESULT_FROM_WIN32(ERROR_CANCELLED)) state = CANCELLED;
        else if (SUCCEEDED(hr) && p->kind == PHOTOS) { path = all_of(d); if (path) state = CHOSEN; }
        else if (SUCCEEDED(hr) && SUCCEEDED(IFileDialog_GetResult(d, &it)) && SUCCEEDED(IShellItem_GetDisplayName(it, SIGDN_FILESYSPATH, &at))) { path = _wcsdup(at); if (path) state = CHOSEN; }
        if (at) CoTaskMemFree(at);
        if (it) IShellItem_Release(it);
        IFileDialog_Release(d);
    }
    if (SUCCEEDED(com)) CoUninitialize();
    AcquireSRWLockExclusive(&g_mu);
    p->path = path; p->state = state; int32_t bell = p->bell;
    if (p->left) { for (Panel **q = &g_panels; *q; q = &(*q)->next) if (*q == p) { *q = p->next; break; } done(p); }
    ReleaseSRWLockExclusive(&g_mu);
    if (bell) SetEvent((HANDLE)(LONG_PTR)bell);
    return 0;
}

// Its ticket; 0: it could not be asked. Windows' own words where `title` and `button` are empty. `from`: the folder it opens in.
uint64_t vw_panel(uint32_t kind, const uint8_t *title, uint64_t tn, const uint8_t *button, uint64_t bn, const uint8_t *name, uint64_t nn, const uint8_t *from, uint64_t fn, int32_t bell) {
    Panel *p = calloc(1, sizeof(*p)); if (!p) return 0;
    p->kind = kind; p->bell = bell; p->title = wide(title, tn); p->button = wide(button, bn); p->name = wide(name, nn); p->from = wide(from, fn);
    HWND front = GetForegroundWindow(); DWORD pid = 0; GetWindowThreadProcessId(front, &pid); if (pid == GetCurrentProcessId()) p->owner = front;
    AcquireSRWLockExclusive(&g_mu); uint64_t ticket = p->ticket = ++g_ticket; p->next = g_panels; g_panels = p; ReleaseSRWLockExclusive(&g_mu);
    HANDLE t = CreateThread(NULL, 0, show, p, 0, NULL);
    if (t) { CloseHandle(t); return ticket; }
    AcquireSRWLockExclusive(&g_mu); g_panels = p->next; ReleaseSRWLockExclusive(&g_mu); done(p); return 0;
}
// -2: the person has not answered; -1: they closed it; -3: it failed; else the path's length. Once it is answered the ticket is worth nothing.
int64_t vw_panel_answer(uint64_t ticket, uint8_t *out, uint64_t cap) {
    int64_t r = -3; AcquireSRWLockExclusive(&g_mu);
    for (Panel **q = &g_panels; *q; q = &(*q)->next) {
        Panel *p = *q; if (p->ticket != ticket) continue;
        if (p->state == WAITS) { r = -2; break; }
        r = p->state == CANCELLED ? -1 : p->state == CHOSEN ? utf8(p->path, out, cap) : -3; if (r == -1 && p->state == CHOSEN) r = -3;
        *q = p->next; done(p); break;
    }
    ReleaseSRWLockExclusive(&g_mu); return r;
}
// Nobody wants it any more. The panel thread closes its own dialog and discards any late choice.
void vw_panel_leave(uint64_t ticket) {
    AcquireSRWLockExclusive(&g_mu);
    for (Panel **q = &g_panels; *q; q = &(*q)->next) { Panel *p = *q; if (p->ticket != ticket) continue; if (p->state == WAITS) { p->left = true; p->bell = 0; } else { *q = p->next; done(p); } break; }
    ReleaseSRWLockExclusive(&g_mu);
}

// ---- The daily reminder of saves that wait, as TrayReminder.kt and Reminder.kt of the released app: a message of an icon in the tray, which Windows 10 and
// 11 show as a toast and keep. The icon stays while the reminder stands; a click on either brings the window. Its window is the one of the locks, below.

static HWND g_lock_window;
enum { SAID = WM_APP + 1, CLICKED = WM_APP + 2, EACH_MINUTE = 1, TRAY = 1 };
static SRWLOCK g_remind_mu = SRWLOCK_INIT; static int64_t g_oldest = -1; static wchar_t g_words[256], g_fired_at[600];
static bool g_shown, g_restore_icon; static UINT g_bar_made; static HICON g_icon;   // the window's thread alone

static int64_t unix_now(void) { FILETIME f; GetSystemTimeAsFileTime(&f); return (int64_t)((((uint64_t)f.dwHighDateTime << 32) | f.dwLowDateTime) / 10000000ull) - 11644473600ll; }
// 10:00 of the day that `at` is in, by the clock on the wall; -1: there is none.
static int64_t ten(int64_t at) {
    SYSTEMTIME l, u; FILETIME f; TIME_ZONE_INFORMATION z;   // of that year: its summer time
    if (at < 0 || at > 200000000000ll) return -1;
    uint64_t t = (uint64_t)(at + 11644473600ll) * 10000000ull; f = (FILETIME){ (DWORD)t, (DWORD)(t >> 32) };
    if (!FileTimeToSystemTime(&f, &u) || !GetTimeZoneInformationForYear(u.wYear, NULL, &z) || !SystemTimeToTzSpecificLocalTime(&z, &u, &l)) return -1;
    l.wHour = 10; l.wMinute = l.wSecond = l.wMilliseconds = 0;
    if (!TzSpecificLocalTimeToSystemTime(&z, &l, &u) || !SystemTimeToFileTime(&u, &f)) return -1;
    return (int64_t)((((uint64_t)f.dwHighDateTime << 32) | f.dwLowDateTime) / 10000000ull) - 11644473600ll;
}
// `Reminder.decide`: once a day, at or after its 10:00, if the oldest save had waited for more than 12 hours then. `last`: when it was shown, 0 for never.
bool vw_reminder_due(int64_t oldest, int64_t now, int64_t last) {
    int64_t today = oldest < 0 ? -1 : ten(now);
    if (today < 0 || now < today) return false;
    return (last > now ? 0 : last) < today && today - oldest > 12 * 3600;
}

static bool now_fired(HANDLE file, int64_t t) {
    DWORD n = 0;
    return SetFilePointerEx(file, (LARGE_INTEGER){0}, NULL, FILE_BEGIN)
        && WriteFile(file, &t, sizeof t, &n, NULL) && n == sizeof t;
}

static NOTIFYICONDATAW tray(HWND h) { return (NOTIFYICONDATAW){ .cbSize = sizeof(NOTIFYICONDATAW), .hWnd = h, .uID = TRAY }; }
static void tray_gone(HWND h) { if (!g_shown) return; NOTIFYICONDATAW d = tray(h); Shell_NotifyIconW(NIM_DELETE, &d); g_shown = false; }
static bool tray_there(HWND h) {
    NOTIFYICONDATAW d = tray(h);
    if (!g_icon) {   // the installer's, beside the program
        wchar_t p[700]; DWORD k = GetModuleFileNameW(NULL, p, 600);
        while (k && k < 600 && p[k - 1] != L'\\') k--;
        if (k && k < 600) { wcscpy_s(p + k, 700 - k, L"vulti.ico"); g_icon = LoadImageW(NULL, p, IMAGE_ICON, GetSystemMetrics(SM_CXSMICON), GetSystemMetrics(SM_CYSMICON), LR_LOADFROMFILE); }
        if (!g_icon) g_icon = LoadIconW(NULL, IDI_APPLICATION);
    }
    d.uFlags = NIF_MESSAGE | NIF_ICON | NIF_TIP | NIF_SHOWTIP; d.uCallbackMessage = CLICKED; d.hIcon = g_icon; wcscpy_s(d.szTip, 128, L"Vulti");
    // A display change can broadcast TaskbarCreated with the old icon still present.
    if (!Shell_NotifyIconW(NIM_ADD, &d) && !Shell_NotifyIconW(NIM_MODIFY, &d)) return false;
    d.uVersion = NOTIFYICON_VERSION_4; Shell_NotifyIconW(NIM_SETVERSION, &d); return g_shown = true;
}
// Explorer may announce TaskbarCreated before it accepts notification icons.
// Retry the old icon on the existing minute timer without reissuing the toast.
static void tray_reset(HWND h) {
    if (!g_shown && !g_restore_icon) return;
    g_shown = false;
    g_restore_icon = !tray_there(h);
}
static void remind(HWND h) {
    int64_t oldest, now = unix_now(); wchar_t words[256], at[600];
    AcquireSRWLockShared(&g_remind_mu); oldest = g_oldest; wcscpy_s(words, 256, g_words); wcscpy_s(at, 600, g_fired_at); ReleaseSRWLockShared(&g_remind_mu);
    if (oldest < 0) { g_restore_icon = false; tray_gone(h); return; }
    if (g_restore_icon) {
        tray_reset(h);
        if (g_restore_icon) return;
    }
    if (!*at || !vw_reminder_due(oldest, now, 0)) return;
    // Hold the marker exclusively from the daily check through Explorer's reply.
    // A failed attempt can then restore its own marker without undoing another.
    HANDLE file = CreateFileW(at, GENERIC_READ | GENERIC_WRITE, 0, NULL, OPEN_ALWAYS, FILE_ATTRIBUTE_NORMAL, NULL);
    if (file == INVALID_HANDLE_VALUE) return;
    int64_t last = 0; DWORD n = 0;
    if (ReadFile(file, &last, sizeof last, &n, NULL)) {
        if (n != sizeof last) last = 0;
        // What cannot be noted is not shown: it would come again each minute.
        if (vw_reminder_due(oldest, now, last) && (g_shown || tray_there(h)) && now_fired(file, now)) {
            NOTIFYICONDATAW d = tray(h); d.uFlags = NIF_INFO; d.dwInfoFlags = NIIF_INFO; wcscpy_s(d.szInfoTitle, 64, L"Vulti"); wcscpy_s(d.szInfo, 256, words);
            if (!Shell_NotifyIconW(NIM_MODIFY, &d)) {
                (void)now_fired(file, last);
                tray_gone(h);
            }
        }
    }
    CloseHandle(file);
}
// The same caption can be used by a browser or by another program.
// For a second launch check the executable as well as the Blood class.
// A reminder belongs to this process alone.
static bool same_program(DWORD pid) {
    HANDLE other = OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, FALSE, pid);
    if (!other) return false;
    DWORD a = 32768, b = 32768;
    wchar_t *names = calloc(a + b, sizeof(*names));
    bool same = names && QueryFullProcessImageNameW(GetCurrentProcess(), 0, names, &a)
        && QueryFullProcessImageNameW(other, 0, names + 32768, &b) && a && a == b
        && CompareStringOrdinal(names, (int)a, names + 32768, (int)b, TRUE) == CSTR_EQUAL;
    free(names);
    CloseHandle(other);
    return same;
}
static HWND main_window(bool here) {
    HWND w = NULL;
    while ((w = FindWindowExW(NULL, w, L"BloodUiWindowClass", L"Vulti")) != NULL) {
        DWORD pid = 0;
        if (!GetWindowThreadProcessId(w, &pid) || !pid) continue;
        if (here ? pid == GetCurrentProcessId() : same_program(pid)) return w;
    }
    return NULL;
}
// 1: nobody can see this program's main window. It is minimised, on another virtual desktop, or Windows shows its lock or asks for rights in front of all.
// Before it is there, and where Windows does not say, it counts as seen.
int32_t vw_hidden(void) {
    HWND w = main_window(true);
    if (!w) return 0;
    DWORD cloaked = 0;
    if (IsIconic(w) || (SUCCEEDED(DwmGetWindowAttribute(w, DWMWA_CLOAKED, &cloaked, sizeof(cloaked))) && cloaked)) return 1;
    HDESK d = OpenInputDesktop(0, FALSE, DESKTOP_READOBJECTS);
    if (!d) return 1;
    CloseDesktop(d);
    return 0;
}
uint64_t vw_main_window(void) { return (uint64_t)(uintptr_t)main_window(false); }

static void bring_window(void) {
    HWND w = main_window(true);
    if (!w) return;
    if (IsIconic(w)) ShowWindow(w, SW_RESTORE);
    SetForegroundWindow(w);
}
// For a question that waits minutes, with another program in front (Main.kt of the released app). Windows gives the keyboard only to a program that the person
// just used, so the window goes above all others for a moment first: it is seen in any case, and the task bar's button blinks where the keyboard stays.
void vw_to_front(void) {
    const UINT stays = SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE;
    HWND w = main_window(true);
    if (!w) return;
    if (IsIconic(w)) ShowWindow(w, SW_RESTORE);
    SetWindowPos(w, HWND_TOPMOST, 0, 0, 0, 0, stays);
    SetForegroundWindow(w);
    SetWindowPos(w, HWND_NOTOPMOST, 0, 0, 0, 0, stays);
}
static volatile LONG g_waits_for_sight;
static DWORD WINAPI wait_for_sight(LPVOID bell) {
    while (vw_hidden()) Sleep(500);
    // Before the bell: whoever hears it asks again, and may want another of these.
    InterlockedExchange(&g_waits_for_sight, 0); SetEvent((HANDLE)bell); return 0;
}
// vw_hidden; and the bell rings once when that is over, so that nobody has to draw the window to ask again.
int32_t vw_sight(int32_t bell) {
    if (!vw_hidden()) return 0;
    if (InterlockedExchange(&g_waits_for_sight, 1)) return 1;
    HANDLE t = CreateThread(NULL, 65536, wait_for_sight, (HANDLE)(intptr_t)bell, STACK_SIZE_PARAM_IS_A_RESERVATION, NULL);
    if (t) { CloseHandle(t); return 1; }
    InterlockedExchange(&g_waits_for_sight, 0); return 0;
}
// The app's one mutex of this session, held till the program ends: `name` is Local\<the app's identifier>, which the installer looks for too
// (windows/pkg/installer.nsi). 0: there is none; GetLastError says whether another program had it first.
uint64_t vw_hold(const uint8_t *name, uint64_t n) {
    wchar_t *w = wide(name, n); if (!w) { SetLastError(ERROR_INVALID_NAME); return 0; }
    HANDLE m = CreateMutexW(NULL, FALSE, w); DWORD e = GetLastError(); free(w); SetLastError(e);
    return (uint64_t)(uintptr_t)m;
}
// What waits now. `oldest`: when its oldest save was made, -1 for nothing. `path`: where it is kept when the reminder was last shown.
void vw_remind(int64_t oldest, const uint8_t *words, uint64_t n, const uint8_t *path, uint64_t pn) {
    wchar_t *w = wide(words, n), *p = wide(path, pn); if (p) for (wchar_t *c = p; *c; c++) if (*c == L'/') *c = L'\\';
    AcquireSRWLockExclusive(&g_remind_mu);
    g_oldest = w && *w && p && wcslen(p) < 600 ? oldest : -1; wcsncpy_s(g_words, 256, w ? w : L"", _TRUNCATE); if (g_oldest >= 0) wcscpy_s(g_fired_at, 600, p);
    ReleaseSRWLockExclusive(&g_remind_mu); free(w); free(p);
    if (g_lock_window) PostMessageW(g_lock_window, SAID, 0, 0);
}

// ---- When the vault locks: as WindowsSession.kt of the released app. A hidden top-level window, for a message-only one hears no broadcasts.

enum { SLEEP = 1, OTHER_ACCOUNT = 2, SCREEN_LOCKED = 3, WOKE = 4 };
static SRWLOCK g_lock_mu = SRWLOCK_INIT; static int g_events[16]; static int g_count; static HANDLE g_dealt; static int32_t g_lock_bell; static HANDLE g_lock_thread;
static void heard(int e) {
    // The event and queue change together. Otherwise an empty poll can
    // acknowledge a new suspend before the window thread sees it.
    AcquireSRWLockExclusive(&g_lock_mu);
    ResetEvent(g_dealt);
    if (g_count < 16) g_events[g_count++] = e;
    ReleaseSRWLockExclusive(&g_lock_mu);
    if (g_lock_bell) SetEvent((HANDLE)(LONG_PTR)g_lock_bell);
}
static LRESULT CALLBACK lock_proc(HWND h, UINT m, WPARAM w, LPARAM l) {
    int e = 0;
    if (m == WM_WTSSESSION_CHANGE) e = w == WTS_SESSION_LOCK ? SCREEN_LOCKED : w == WTS_CONSOLE_DISCONNECT || w == WTS_REMOTE_DISCONNECT || w == WTS_SESSION_LOGOFF ? OTHER_ACCOUNT : 0;
    if (m == WM_POWERBROADCAST && w == PBT_APMSUSPEND) e = SLEEP;
    // Sent at each waking, whether a person is there or not.
    if (m == WM_POWERBROADCAST && w == PBT_APMRESUMEAUTOMATIC) e = WOKE;
    if (m == WM_ENDSESSION && w) e = OTHER_ACCOUNT;
    if (e) {
        heard(e);
        // Windows goes on when this returns, and gives a program two seconds before it sleeps and five at the end of a session: the vault locks first, and what
        // was pressed Save on is written.
        if (e == SLEEP || m == WM_ENDSESSION) WaitForSingleObject(g_dealt, m == WM_ENDSESSION ? 4000 : 1500);
    }
    if (m == SAID || (m == WM_TIMER && w == EACH_MINUTE)) { remind(h); return 0; }
    if (m == CLICKED) { int what = LOWORD(l); if (what == NIN_SELECT || what == NIN_KEYSELECT || what == NIN_BALLOONUSERCLICK) bring_window(); return 0; }
    if (m == g_bar_made && g_bar_made) { tray_reset(h); return 0; }
    if (m == WM_CLOSE) { DestroyWindow(h); return 0; }
    if (m == WM_DESTROY) { g_restore_icon = false; tray_gone(h); PostQuitMessage(0); return 0; }
    return DefWindowProcW(h, m, w, l);
}
static DWORD WINAPI lock_loop(LPVOID ready) {
    WNDCLASSW c = { .lpfnWndProc = lock_proc, .hInstance = GetModuleHandleW(NULL), .lpszClassName = L"VultiBloodSession" }; RegisterClassW(&c);
    HWND h = g_lock_window = CreateWindowExW(0, c.lpszClassName, L"Vulti session", 0, 0, 0, 0, 0, NULL, NULL, c.hInstance, NULL);
    HPOWERNOTIFY power = h ? RegisterSuspendResumeNotification(h, DEVICE_NOTIFY_WINDOW_HANDLE) : NULL;
    bool told = h && WTSRegisterSessionNotification(h, NOTIFY_FOR_THIS_SESSION);
    g_bar_made = RegisterWindowMessageW(L"TaskbarCreated"); if (h) SetTimer(h, EACH_MINUTE, 60000, NULL);
    SetEvent((HANDLE)ready);
    CloseHandle((HANDLE)ready);
    MSG m;
    while (h && GetMessageW(&m, NULL, 0, 0) > 0) DispatchMessageW(&m);
    if (told) WTSUnRegisterSessionNotification(h);
    if (power) UnregisterSuspendResumeNotification(power);
    return 0;
}
// 1: it is watched for; `bell` rings for each.
int32_t vw_lock_watch(int32_t bell) {
    HANDLE ready = CreateEventW(NULL, TRUE, FALSE, NULL); g_dealt = CreateEventW(NULL, TRUE, TRUE, NULL); g_lock_bell = bell;
    // A slow startup may outlast the caller's wait. The worker signals its
    // own handle, so the caller can always close the waiting handle.
    HANDLE notifier = NULL;
    if (ready && g_dealt && DuplicateHandle(GetCurrentProcess(), ready, GetCurrentProcess(), &notifier, 0, FALSE, DUPLICATE_SAME_ACCESS)) {
        g_lock_thread = CreateThread(NULL, 0, lock_loop, notifier, 0, NULL);
        if (!g_lock_thread) CloseHandle(notifier);
    }
    if (!g_lock_thread) {
        if (ready) CloseHandle(ready);
        if (g_dealt) { CloseHandle(g_dealt); g_dealt = NULL; }
        return 0;
    }
    WaitForSingleObject(ready, 5000); CloseHandle(ready); return g_lock_window != NULL;
}
// What came, the oldest first; 0: nothing more, and all before it is dealt with.
int32_t vw_lock_next(void) {
    int e = 0; AcquireSRWLockExclusive(&g_lock_mu);
    if (g_count) { e = g_events[0]; g_count--; for (int i = 0; i < g_count; i++) g_events[i] = g_events[i + 1]; }
    if (!e && g_dealt) SetEvent(g_dealt);
    ReleaseSRWLockExclusive(&g_lock_mu);
    return e;
}
void vw_lock_end(void) { if (g_lock_window) PostMessageW(g_lock_window, WM_CLOSE, 0, 0); if (g_lock_thread) { WaitForSingleObject(g_lock_thread, 2000); CloseHandle(g_lock_thread); g_lock_thread = NULL; } }

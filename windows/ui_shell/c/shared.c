// The folder that the accounts of one PC share, for windows/ui_shell/accounts_win.blood: WindowsAccounts.kt of the released app, with its rights. Every account
// can write there, so who owns a file is all that is trusted about it; it is asked of the opened file. Unlike there, a file or folder has its rights and owner
// from the moment it is made, and where a handle leads is asked of Windows, so that no link or junction on the way is followed.
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <aclapi.h>
#include <lm.h>
#include <sddl.h>
#include <shlobj.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

enum { PATH_MOST = 1024 };
static wchar_t g_root[PATH_MOST]; static wchar_t g_sid[200], g_family[200]; static uint32_t g_me; static bool g_there;   // set once, before anything else is asked

static bool wide(const uint8_t *s, uint64_t n, wchar_t *w) {
    if (!n) { *w = 0; return true; }
    int k = n < PATH_MOST ? MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, (const char *)s, (int)n, w, PATH_MOST - 1) : 0; w[k > 0 ? k : 0] = 0;
    for (wchar_t *c = w; *c; c++) { if (*c == L'/') *c = L'\\'; else if (*c < 32 || wcschr(L"\\:*?\"<>|", *c)) return false; }   // no stream, no device, no pattern
    return k > 0 && (int)wcslen(w) == k;
}
static int64_t utf8(const wchar_t *w, uint8_t *out, uint64_t cap) { int n = WideCharToMultiByte(CP_UTF8, WC_ERR_INVALID_CHARS, w, -1, NULL, 0, NULL, NULL); return n > 0 && (uint64_t)n <= cap ? WideCharToMultiByte(CP_UTF8, WC_ERR_INVALID_CHARS, w, -1, (char *)out, n, NULL, NULL) - 1 : -1; }
static bool whole(const wchar_t *path, wchar_t *out) { return path ? swprintf_s(out, PATH_MOST, *path ? L"%ls\\%ls" : L"%ls", g_root, path) > 0 : false; }
// Whether the handle is of the very place `at`: nothing on the way was a link.
static bool is_at(HANDLE h, const wchar_t *at) { wchar_t is[PATH_MOST]; DWORD n = GetFinalPathNameByHandleW(h, is, PATH_MOST, FILE_NAME_NORMALIZED | VOLUME_NAME_DOS); return n && n < PATH_MOST && !_wcsicmp(is, at); }
static HANDLE opened(const wchar_t *at, DWORD access, bool folder) {
    HANDLE h = CreateFileW(at, access, FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE, NULL, OPEN_EXISTING, FILE_FLAG_OPEN_REPARSE_POINT | (folder ? FILE_FLAG_BACKUP_SEMANTICS : 0), NULL);
    if (h != INVALID_HANDLE_VALUE && !is_at(h, at)) { CloseHandle(h); h = INVALID_HANDLE_VALUE; }
    return h;
}
static bool kind(HANDLE h, bool folder, uint64_t *size) {
    BY_HANDLE_FILE_INFORMATION i; if (GetFileType(h) != FILE_TYPE_DISK || !GetFileInformationByHandle(h, &i) || (i.dwFileAttributes & FILE_ATTRIBUTE_REPARSE_POINT)) return false;
    if (size) *size = (uint64_t)i.nFileSizeHigh << 32 | i.nFileSizeLow;
    return !!(i.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY) == folder;
}
static bool folder_at(const wchar_t *at) { HANDLE h = opened(at, FILE_READ_ATTRIBUTES, true); if (h == INVALID_HANDLE_VALUE) return false; bool ok = kind(h, true, NULL); CloseHandle(h); return ok; }

// "S-1-5-21-a-b-c-1001": the family and the last number. An account's number is its own only within one machine or domain, so another family is nobody's.
static bool number(const wchar_t *sid, uint32_t *id) {
    size_t f = wcslen(g_family); if (wcsncmp(sid, g_family, f) || sid[f] != L'-' || sid[f + 1] < L'0' || sid[f + 1] > L'9') return false;
    wchar_t *end; unsigned long long n = _wcstoui64(sid + f + 1, &end, 10); *id = (uint32_t)n; return !*end && n <= 0xFFFFFFFFull;
}
static bool owner(HANDLE h, uint32_t *id) {
    PSID o = NULL; PSECURITY_DESCRIPTOR d = NULL; LPWSTR s = NULL; bool ok = !GetSecurityInfo(h, SE_FILE_OBJECT, OWNER_SECURITY_INFORMATION, &o, NULL, NULL, NULL, &d) && o && ConvertSidToStringSidW(o, &s) && number(s, id);
    LocalFree(s); LocalFree(d); return ok;
}

// The folder `name` in the public one. 1: this account has a number, which `vs_me` gives. The folder itself need not be there.
int32_t vs_begin(const uint8_t *name, uint64_t n) {
    wchar_t w[PATH_MOST]; HANDLE t = NULL; DWORD k = 0; PWSTR pub = NULL; LPWSTR s = NULL; union { TOKEN_USER u; BYTE room[256]; } u; if (g_there) return 1;
    bool ok = wide(name, n, w) && SUCCEEDED(SHGetKnownFolderPath(&FOLDERID_Public, 0, NULL, &pub)) && OpenProcessToken(GetCurrentProcess(), TOKEN_QUERY, &t) && GetTokenInformation(t, TokenUser, &u, sizeof(u), &k) && ConvertSidToStringSidW(u.u.User.Sid, &s);
    if (ok) {
        wcscpy_s(g_sid, 200, s); wcscpy_s(g_family, 200, s); wchar_t *dash = wcsrchr(g_family, L'-'); if (dash) *dash = 0; ok = dash && number(g_sid, &g_me);
        HANDLE h = ok ? CreateFileW(pub, FILE_READ_ATTRIBUTES, FILE_SHARE_READ | FILE_SHARE_WRITE, NULL, OPEN_EXISTING, FILE_FLAG_BACKUP_SEMANTICS, NULL) : INVALID_HANDLE_VALUE;
        if (h != INVALID_HANDLE_VALUE) { DWORD m = GetFinalPathNameByHandleW(h, g_root, PATH_MOST, FILE_NAME_NORMALIZED | VOLUME_NAME_DOS); ok = m && m < PATH_MOST && !wcscat_s(g_root, PATH_MOST, L"\\") && !wcscat_s(g_root, PATH_MOST, w); CloseHandle(h); } else ok = false;
    }
    LocalFree(s); CoTaskMemFree(pub); if (t) CloseHandle(t);
    return g_there = ok;
}
uint32_t vs_me(void) { return g_me; }
// The full name of a person's account, else its short one; -1: there is none.
int64_t vs_name(uint32_t id, uint8_t *out, uint64_t cap) {
    wchar_t s[260], name[257], place[257]; DWORD n = 257, p = 257; SID_NAME_USE use; PSID sid = NULL; int64_t r = -1; if (!g_there) return -1;
    swprintf_s(s, 260, L"%ls-%lu", g_family, (unsigned long)id);
    if (ConvertStringSidToSidW(s, &sid) && LookupAccountSidW(NULL, sid, name, &n, place, &p, &use) && use == SidTypeUser) {
        USER_INFO_10 *i = NULL; if (!NetUserGetInfo(NULL, name, 10, (LPBYTE *)&i) && i && i->usri10_full_name && i->usri10_full_name[wcsspn(i->usri10_full_name, L" \t")]) r = utf8(i->usri10_full_name, out, cap); else r = utf8(name, out, cap);
        if (i) NetApiBufferFree(i);
    }
    LocalFree(sid); return r;
}
// A regular file of at most `most` bytes: how long it is, and whose. Without `out` nothing is read. -1: none such, or of nobody known here.
int64_t vs_read(const uint8_t *path, uint64_t n, uint64_t most, uint32_t *whose, uint64_t one, uint8_t *out, uint64_t cap) {
    wchar_t w[PATH_MOST], at[PATH_MOST]; uint64_t size = 0; int64_t r = -1; if (!g_there || one != 1 || !n || !wide(path, n, w) || !whole(w, at)) return -1;
    HANDLE h = opened(at, (cap ? GENERIC_READ : FILE_READ_ATTRIBUTES) | READ_CONTROL, false); if (h == INVALID_HANDLE_VALUE) return -1;
    if (kind(h, false, &size) && size <= most && owner(h, whose)) {
        if (!cap) r = (int64_t)size;
        else if (size <= cap) { uint64_t got = 0; DWORD k = 1; while (got < size && ReadFile(h, out + got, (DWORD)min(size - got, 1 << 24), &k, NULL) && k) got += k; if (got == size) r = (int64_t)size; else SecureZeroMemory(out, (size_t)size); }
    }
    CloseHandle(h); return r;
}
// The names in a folder, each ended by a zero. How long all are, or -1; more than `cap` asks for more room.
int64_t vs_names(const uint8_t *path, uint64_t n, uint8_t *out, uint64_t cap) {
    wchar_t w[PATH_MOST], at[PATH_MOST]; if (!g_there || !wide(path, n, w) || !whole(w, at) || !folder_at(at) || wcscat_s(at, PATH_MOST, L"\\*")) return -1;
    WIN32_FIND_DATAW f; HANDLE h = FindFirstFileW(at, &f); uint64_t all = 0; if (h == INVALID_HANDLE_VALUE) return -1;
    do {
        if (!wcscmp(f.cFileName, L".") || !wcscmp(f.cFileName, L"..")) continue;
        uint8_t name[1100]; int64_t k = utf8(f.cFileName, name, sizeof(name)); if (k < 0) continue;
        if (all + (uint64_t)k + 1 <= cap) memcpy(out + all, name, (size_t)k + 1);
        all += (uint64_t)k + 1;
    } while (FindNextFileW(h, &f));
    FindClose(h); return (int64_t)all;
}

// WinSddl: SYSTEM and administrators all; everybody may look and add, and nobody delete another's. `deep`: two levels down or more (inbox/<mark>, shares/<id>), where
// who made the folder manages what others put in; above that they too only keep what is theirs.
static PSECURITY_DESCRIPTOR rights(bool folder, bool deep) {
    wchar_t s[900]; PSECURITY_DESCRIPTOR d = NULL;
    if (folder) swprintf_s(s, 900, L"O:%lsD:P(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)(A;;%ls;;;%ls)(A;OICIIO;FA;;;CO)(A;;0x1200af;;;BU)(A;OICIIO;FR;;;BU)", g_sid, deep ? L"FA" : L"0x1701af", g_sid);
    else swprintf_s(s, 900, L"O:%lsD:P(A;;FA;;;SY)(A;;FA;;;BA)(A;;FA;;;%ls)(A;;FR;;;BU)", g_sid, g_sid);
    return ConvertStringSecurityDescriptorToSecurityDescriptorW(s, SDDL_REVISION_1, &d, NULL) ? d : NULL;
}
static bool make(const wchar_t *at, bool deep) {
    SECURITY_ATTRIBUTES a = { sizeof(a), rights(true, deep), FALSE }; if (!a.lpSecurityDescriptor) return false;
    bool ok = CreateDirectoryW(at, &a) || GetLastError() == ERROR_ALREADY_EXISTS; LocalFree(a.lpSecurityDescriptor); return ok && folder_at(at);
}
// The folders on the way to `at`, each made if it is not there. Where the last name begins, or 0.
static size_t way(wchar_t *at) {
    if (!make(g_root, false)) return 0;
    int depth = 0; size_t name = wcslen(g_root) + 1;
    for (size_t i = name; at[i]; i++) if (at[i] == L'\\') { at[i] = 0; bool ok = make(at, ++depth >= 2); at[i] = L'\\'; if (!ok) return 0; name = i + 1; }
    return name;
}
// A folder two levels down, for others to write in, whose maker may take away what they wrote. 1: it is there, whoever made it.
int32_t vs_make(const uint8_t *path, uint64_t n) { wchar_t w[PATH_MOST], at[PATH_MOST]; return g_there && n && wide(path, n, w) && whole(w, at) && way(at) && make(at, true); }
// A new file, beside the place and then in it, whole; the folders on the way are made. What is there of another account stays. 1: done.
int32_t vs_write(const uint8_t *path, uint64_t n, const uint8_t *bytes, uint64_t bn, uint64_t random) {
    wchar_t w[PATH_MOST], at[PATH_MOST], next[PATH_MOST]; if (!g_there || !n || !wide(path, n, w) || !whole(w, at)) return 0;
    size_t name = way(at); if (!name) return 0;
    if (swprintf_s(next, PATH_MOST, L"%.*ls.%ls.%016llx.tmp", (int)name, at, at + name, (unsigned long long)random) < 0) return 0;
    SECURITY_ATTRIBUTES a = { sizeof(a), rights(false, false), FALSE }; if (!a.lpSecurityDescriptor) return 0;
    HANDLE h = CreateFileW(next, GENERIC_WRITE, 0, &a, CREATE_NEW, FILE_ATTRIBUTE_NORMAL | FILE_FLAG_OPEN_REPARSE_POINT, NULL); LocalFree(a.lpSecurityDescriptor); if (h == INVALID_HANDLE_VALUE) return 0;
    bool ok = is_at(h, next); uint64_t done = 0; DWORD k = 1;
    while (ok && done < bn) { ok = WriteFile(h, bytes + done, (DWORD)min(bn - done, 1 << 24), &k, NULL) && k; done += k; }
    CloseHandle(h); ok = ok && MoveFileExW(next, at, MOVEFILE_REPLACE_EXISTING); if (!ok) DeleteFileW(next);
    return ok;
}
// One file, or a link itself; or a folder that is empty. 1: it is gone.
int32_t vs_remove(const uint8_t *path, uint64_t n, uint32_t folder) {
    wchar_t w[PATH_MOST], at[PATH_MOST]; if (!g_there || !n || !wide(path, n, w) || !whole(w, at)) return 0;
    HANDLE h = opened(at, DELETE | FILE_READ_ATTRIBUTES, true); if (h == INVALID_HANDLE_VALUE) return 0;
    BY_HANDLE_FILE_INFORMATION i; bool ok = GetFileInformationByHandle(h, &i); bool dir = ok && (i.dwFileAttributes & FILE_ATTRIBUTE_DIRECTORY) && !(i.dwFileAttributes & FILE_ATTRIBUTE_REPARSE_POINT);
    FILE_DISPOSITION_INFO d = { TRUE }; ok = ok && dir == !!folder && SetFileInformationByHandle(h, FileDispositionInfo, &d, sizeof(d)); CloseHandle(h); return ok;
}

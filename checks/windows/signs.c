// signs.exe PROGRAM      what Windows finds in a program's resources: its description and version, how many icons and how large the largest is, and its manifest
#include <windows.h>
#include <shellapi.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
static BOOL CALLBACK one(HMODULE m, LPCWSTR t, LPWSTR n, LONG_PTR to) { (void)t; HRSRC r = FindResourceW(m, n, RT_ICON); if (r && SizeofResource(m, r) > *(DWORD *)to) *(DWORD *)to = SizeofResource(m, r); return TRUE; }
int main(void) {
    int n; wchar_t **a = CommandLineToArgvW(GetCommandLineW(), &n); if (n < 2) return 2; DWORD z = 0, k = GetFileVersionInfoSizeW(a[1], &z); void *b = malloc(k + 1); UINT l; wchar_t *d = L"?", *v = L"?"; VS_FIXEDFILEINFO *f = NULL;
    if (!k || !GetFileVersionInfoW(a[1], 0, k, b)) { puts("no version"); return 1; }
    VerQueryValueW(b, L"\\StringFileInfo\\040904b0\\FileDescription", (void **)&d, &l); VerQueryValueW(b, L"\\StringFileInfo\\040904b0\\ProductVersion", (void **)&v, &l); VerQueryValueW(b, L"\\", (void **)&f, &l);
    HMODULE m = LoadLibraryExW(a[1], NULL, LOAD_LIBRARY_AS_DATAFILE); DWORD most = 0; EnumResourceNamesW(m, RT_ICON, one, (LONG_PTR)&most); HRSRC r = FindResourceW(m, MAKEINTRESOURCEW(1), RT_MANIFEST); char *x = r ? LockResource(LoadResource(m, r)) : NULL;
    printf("%ls | %ls | %lu.%lu.%lu.%lu | %u icon, its largest picture %lu bytes | manifest %s\n", d, v, f ? f->dwFileVersionMS >> 16 : 0, f ? f->dwFileVersionMS & 0xFFFF : 0, f ? f->dwFileVersionLS >> 16 : 0, f ? f->dwFileVersionLS & 0xFFFF : 0, ExtractIconExW(a[1], -1, NULL, NULL, 0), most, x && SizeofResource(m, r) > 100 && !memcmp(x, "<", 1) ? "there" : "none");
    return 0;
}

// as.exe USER PASSWORD PROGRAM WORD...      starts a program as another account of this PC, in C:\Users\Public, with what it says as this one's; and gives its exit code.
#include <windows.h>
#include <shellapi.h>
#include <stdio.h>
#include <wchar.h>
int main(void) {
    int n; wchar_t **a = CommandLineToArgvW(GetCommandLineW(), &n);
    if (n < 4) return 2;
    wchar_t line[32000] = L""; for (int i = 3; i < n; i++) {
        const wchar_t *q = i == 3 || !*a[i] || wcschr(a[i], L' ') ? L"\"" : L"";   // cmd.exe does not know a "/c" that is quoted
        if (i > 3) wcscat_s(line, 32000, L" "); wcscat_s(line, 32000, q); wcscat_s(line, 32000, a[i]); wcscat_s(line, 32000, q);
    }
    SECURITY_ATTRIBUTES s = { sizeof(s), NULL, TRUE }; HANDLE r, w; if (!CreatePipe(&r, &w, &s, 0)) return 3;
    STARTUPINFOW i = { .cb = sizeof(i), .dwFlags = STARTF_USESTDHANDLES, .hStdOutput = w, .hStdError = w }; PROCESS_INFORMATION p;
    if (!CreateProcessWithLogonW(a[1], L".", a[2], 0, NULL, line, CREATE_NO_WINDOW, NULL, L"C:\\Users\\Public", &i, &p)) { printf("not started: %lu\n", GetLastError()); return 3; }
    CloseHandle(w); char b[4096]; DWORD k; while (ReadFile(r, b, sizeof(b), &k, NULL) && k) fwrite(b, 1, k, stdout);
    WaitForSingleObject(p.hProcess, INFINITE); GetExitCodeProcess(p.hProcess, &k); return (int)k;
}

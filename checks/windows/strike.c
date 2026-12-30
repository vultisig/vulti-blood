// strike.exe PROGRAM ARGS...      starts one of ours with its own window, stdin open, and Windows' own way with faults, lets it run three seconds, and makes a thread begin in it
// where there is nothing: a fault as any other, in the program as it ships. Says how it ended. For runner.sh's step `fault`.
#include <windows.h>
#include <stdio.h>
#include <string.h>
int main(int n, char **a) {
    if (n < 2) return 2;
    char c[4000] = ""; for (int i = 1; i < n; i++) { if (strlen(c) + strlen(a[i]) + 4 > 4000) return 2; strcat(c, "\""); strcat(c, a[i]); strcat(c, i + 1 < n ? "\" " : "\""); }
    SECURITY_ATTRIBUTES s = { sizeof s, NULL, TRUE }; HANDLE in, keep, none = CreateFileA("NUL", GENERIC_WRITE, FILE_SHARE_WRITE, &s, OPEN_EXISTING, 0, NULL);
    if (!CreatePipe(&in, &keep, &s, 0)) return 2;
    SetHandleInformation(keep, HANDLE_FLAG_INHERIT, 0);
    STARTUPINFOA w = { .cb = sizeof w, .dwFlags = STARTF_USESTDHANDLES, .hStdInput = in, .hStdOutput = none, .hStdError = none }; PROCESS_INFORMATION p; DWORD r = 0;
    if (!CreateProcessA(NULL, c, NULL, NULL, TRUE, CREATE_DEFAULT_ERROR_MODE | CREATE_NO_WINDOW, NULL, NULL, &w, &p)) { printf("not started: %lu\n", GetLastError()); return 3; }
    if (WaitForSingleObject(p.hProcess, 3000) != WAIT_TIMEOUT) { GetExitCodeProcess(p.hProcess, &r); printf("over before: %08lx\n", r); return 4; }
    if (!CreateRemoteThread(p.hProcess, NULL, 0, (LPTHREAD_START_ROUTINE)(ULONG_PTR)8, NULL, 0, NULL)) { printf("no thread: %lu\n", GetLastError()); TerminateProcess(p.hProcess, 1); return 5; }
    if (WaitForSingleObject(p.hProcess, 60000) != WAIT_OBJECT_0) { puts("it did not end"); TerminateProcess(p.hProcess, 1); return 6; }
    GetExitCodeProcess(p.hProcess, &r); printf("%08lx\n", r); return r != 0xC0000005u;
}

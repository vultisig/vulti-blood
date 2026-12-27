// caller.exe talk SOCKET FRAME...     connects, sends each frame and prints the answers; "#N" is a frame of N bytes, whose answer is only counted
// caller.exe start PROGRAM ARG...     starts PROGRAM with a pipe of its own making as its stdin, as a browser starts a native host, and gives its exit code
// caller.exe host PROGRAM FRAME...    starts PROGRAM as a native host, by two pipes, sends it each frame and prints the answers; then closes the pipe and says how it ended
// caller.exe hold SOCKET N            opens N connections that send nothing, and keeps them for a second
#include <winsock2.h>
#include <afunix.h>
#include <windows.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
static SOCKET dial(const char *path) {
    struct sockaddr_un a = { AF_UNIX }; strncpy(a.sun_path, path, sizeof(a.sun_path) - 1); SOCKET s = socket(AF_UNIX, SOCK_STREAM, 0);
    if (s == INVALID_SOCKET || connect(s, (struct sockaddr *)&a, sizeof(a))) { printf("no socket: %d\n", WSAGetLastError()); exit(3); }
    return s;
}
static int all(SOCKET s, char *p, int n, int out) { while (n > 0) { int k = out ? send(s, p, n, 0) : recv(s, p, n, 0); if (k <= 0) return 0; p += k; n -= k; } return 1; }
int main(int n, char **a) {
    WSADATA d; WSAStartup(0x202, &d); setvbuf(stdout, NULL, _IONBF, 0); if (n < 3) return 2;
    if (!strcmp(a[1], "hold")) { int k = atoi(a[3]); for (int i = 0; i < k; i++) dial(a[2]); Sleep(1000); puts("held"); return 0; }
    if (!strcmp(a[1], "talk")) {
        SOCKET s = dial(a[2]);
        for (int i = 3; i < n; i++) {
            unsigned len = a[i][0] == '#' ? (unsigned)strtoul(a[i] + 1, NULL, 10) : (unsigned)strlen(a[i]), back = 0; char *b = malloc(len + 5u); memcpy(b, &len, 4); if (a[i][0] == '#') memset(b + 4, 'x', len); else memcpy(b + 4, a[i], len);
            if (!all(s, b, (int)len + 4, 1) || !all(s, (char *)&back, 4, 0)) { puts("closed"); return 4; }
            char *r = calloc(1, back + 1u); if (!all(s, r, (int)back, 0)) { puts("closed in the answer"); return 5; }
            if (a[i][0] == '#') printf("%.8s and %u bytes\n", r, back); else puts(r);
            free(b); free(r);
        }
        return 0;
    }
    if (!strcmp(a[1], "host")) {
        SECURITY_ATTRIBUTES h = { sizeof(h), NULL, TRUE }; HANDLE ir, iw, or, ow; CreatePipe(&ir, &iw, &h, 0); CreatePipe(&or, &ow, &h, 0); SetHandleInformation(iw, 1, 0); SetHandleInformation(or, 1, 0);
        STARTUPINFOA s = { sizeof(s) }; s.dwFlags = STARTF_USESTDHANDLES; s.hStdInput = ir; s.hStdOutput = ow; s.hStdError = GetStdHandle(STD_ERROR_HANDLE); PROCESS_INFORMATION q; DWORD k, code = 9; char c[2000]; snprintf(c, sizeof c, "\"%s\"", a[2]);
        if (!CreateProcessA(a[2], c, NULL, NULL, TRUE, 0, NULL, NULL, &s, &q)) { printf("not started: %lu\n", GetLastError()); return 6; }
        CloseHandle(ir); CloseHandle(ow);
        for (int i = 3; i < n; i++) {
            unsigned len = a[i][0] == '#' ? (unsigned)strtoul(a[i] + 1, NULL, 10) : (unsigned)strlen(a[i]), back = 0; char *b = malloc(len + 5u); memcpy(b, &len, 4); if (a[i][0] == '#') memset(b + 4, 'x', len); else memcpy(b + 4, a[i], len);
            if (!WriteFile(iw, b, len + 4, &k, NULL)) { puts("it does not read"); break; }
            for (char *p = (char *)&back; p < (char *)(&back + 1); p += k) if (!ReadFile(or, p, (DWORD)((char *)(&back + 1) - p), &k, NULL) || !k) { puts("it says nothing"); goto over; }
            char *r = calloc(1, back + 1u); for (unsigned g = 0; g < back; g += k) if (!ReadFile(or, r + g, back - g, &k, NULL) || !k) { puts("it stops in its answer"); goto over; }
            if (a[i][0] == '#') printf("%.60s and %u bytes\n", r, back); else puts(r);
        }
over:   CloseHandle(iw); if (WaitForSingleObject(q.hProcess, 10000)) { puts("it does not end"); TerminateProcess(q.hProcess, 1); } GetExitCodeProcess(q.hProcess, &code); printf("ended %lu\n", code); return 0;
    }
    SECURITY_ATTRIBUTES in = { sizeof(in), NULL, TRUE }; HANDLE r, w; CreatePipe(&r, &w, &in, 0); SetHandleInformation(w, HANDLE_FLAG_INHERIT, 0);
    char c[4000] = ""; for (int i = 2; i < n; i++) { strcat(c, "\""); strcat(c, a[i]); strcat(c, "\" "); }
    STARTUPINFOA si = { sizeof(si) }; si.dwFlags = STARTF_USESTDHANDLES; si.hStdInput = r; si.hStdOutput = GetStdHandle(STD_OUTPUT_HANDLE); si.hStdError = GetStdHandle(STD_ERROR_HANDLE); PROCESS_INFORMATION p; DWORD code = 9;
    if (!CreateProcessA(a[2], c, NULL, NULL, TRUE, 0, NULL, NULL, &si, &p)) { printf("not started: %lu\n", GetLastError()); return 6; }
    CloseHandle(r); WaitForSingleObject(p.hProcess, 30000); GetExitCodeProcess(p.hProcess, &code); return (int)code;
}

// hold.exe FILE      has FILE open and shares it with nobody, until it is ended.
#include <windows.h>
#include <stdio.h>
int main(int n, char **a) { wchar_t w[600]; MultiByteToWideChar(65001, 0, a[1], -1, w, 600); HANDLE h = CreateFileW(w, GENERIC_READ | GENERIC_WRITE, 0, NULL, OPEN_EXISTING, 0, NULL); printf(h == INVALID_HANDLE_VALUE ? "no %lu\n" : "holds\n", GetLastError()); fflush(stdout); Sleep(h == INVALID_HANDLE_VALUE ? 0 : 600000); return h == INVALID_HANDLE_VALUE; }

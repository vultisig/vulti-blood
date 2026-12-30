// fault.exe n|u|a   a fault on purpose: a write to nowhere, an instruction that is none, abort. Built with -DWITH it has the app's own answer to one
// (windows/ui_shell/c/no_dumps.c, decision 63); without, it is the control. Under Wine the control reaches the debugger; the other must not.
#ifdef WITH
#include "../../windows/ui_shell/c/no_dumps.c"
#else
#include <windows.h>
#include <stdlib.h>
#endif
#include <stdio.h>
int main(int n, char **a) {
    if (a[1][0] == '!') {   // the same in a program of its own with Windows' own way with faults: Git Bash hands down that they are to be passed over
        char c[600]; STARTUPINFOA s = { sizeof s }; PROCESS_INFORMATION p; DWORD r = 0; GetModuleFileNameA(NULL, c + 1, 500); c[0] = '"'; lstrcatA(c, "\" "); lstrcatA(c, a[1] + 1);
        if (!CreateProcessA(NULL, c, NULL, NULL, FALSE, CREATE_DEFAULT_ERROR_MODE | CREATE_NO_WINDOW, NULL, NULL, &s, &p)) return 2;
        WaitForSingleObject(p.hProcess, 60000); GetExitCodeProcess(p.hProcess, &r); printf("%08lx\n", r); return 0;
    }
    puts("start"); fflush(stdout); switch (a[1][0]) { case 'n': *(volatile int *)8 = 1; break; case 'u': __builtin_trap(); case 'a': abort(); case 'w': Sleep(INFINITE);
    case 'q': {   // what the runtime does with its last words
#ifdef WITH
        vw_quiet();
#endif
        DWORD d; WriteFile(GetStdHandle(STD_ERROR_HANDLE), "values at hand", 14, &d, NULL); } } puts("end"); return 0; }

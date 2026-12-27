// fault.exe n|u|a   a fault on purpose: a write to nowhere, an instruction that is none, abort. Built with -DWITH it has the app's own answer to one
// (windows/ui_shell/c/system.c, decision 63); without, it is the control. Under Wine the control reaches the debugger; the other must not.
#ifdef WITH
#include "../../windows/ui_shell/c/system.c"
#else
#include <windows.h>
#include <stdlib.h>
#endif
#include <stdio.h>
int main(int n, char **a) { puts("start"); fflush(stdout); switch (a[1][0]) { case 'n': *(volatile int *)8 = 1; break; case 'u': __builtin_trap(); case 'a': abort(); } puts("end"); return 0; }

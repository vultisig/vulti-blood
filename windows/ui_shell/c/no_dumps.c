// For every program that ships: vulti.exe (workspace.sh) and the two helpers (helpers.sh). checks/windows/runner.sh fault makes each of them fail and looks for a dump.
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <stdlib.h>

// Decision 63: when the program fails nothing of its memory is written out. Windows' error reporting, which makes the reports and the dumps, is reached when
// nobody answers a fault: here somebody does, and ends the program. `abort` is told not to ask for a report; what still gets there goes without the heap.
// Not the list of programs to leave out: it knows them by name alone, and the released app has the same.
static LONG WINAPI ends_here(EXCEPTION_POINTERS *e) { TerminateProcess(GetCurrentProcess(), e->ExceptionRecord->ExceptionCode); return EXCEPTION_EXECUTE_HANDLER; }
__attribute__((constructor)) static void no_dumps(void) {
    SetErrorMode(GetErrorMode() | SEM_NOGPFAULTERRORBOX | SEM_FAILCRITICALERRORS);
    SetUnhandledExceptionFilter(ends_here);
    _set_abort_behavior(0, _WRITE_ABORT_MSG | _CALL_REPORTFAULT);
    HRESULT (WINAPI *flags)(DWORD) = (void *)GetProcAddress(GetModuleHandleW(L"kernel32.dll"), "WerSetFlags");
    if (flags) flags(1);   // WER_FAULT_REPORTING_FLAG_NOHEAP
}

// The runtime says why it ended, with the values at hand, on standard error, and who starts a helper may keep that. A person at a console sees it, and nobody
// keeps it. The app: when a person starts it (real_app.blood). The helpers: always (helpers.sh).
void vw_quiet(void) {
    HANDLE e = GetStdHandle(STD_ERROR_HANDLE); DWORD mode;
    if (e == NULL || e == INVALID_HANDLE_VALUE || GetConsoleMode(e, &mode)) return;
    HANDLE none = CreateFileW(L"NUL", GENERIC_WRITE, FILE_SHARE_READ | FILE_SHARE_WRITE, NULL, OPEN_EXISTING, 0, NULL);
    SetStdHandle(STD_ERROR_HANDLE, none == INVALID_HANDLE_VALUE ? NULL : none);
}
#ifdef HELPER
__attribute__((constructor)) static void quiet(void) { vw_quiet(); }
#endif

// Linked into a test program to be looked into: its lines come out at once, and a fault says where it was.
#include <windows.h>
#include <stdio.h>
#include <stdint.h>
static LONG CALLBACK fell(EXCEPTION_POINTERS *e) {
    DWORD c = e->ExceptionRecord->ExceptionCode; if (c != 0xC0000005u && c != 0xC0000409u && c != 0xC00000FDu && c != 0x80000003u && c != 0xC000001Du) return EXCEPTION_CONTINUE_SEARCH;
    HMODULE me = GetModuleHandleW(NULL); void *at[40]; USHORT n = 0; CONTEXT x = *e->ContextRecord; char s[1200]; int k = 0;
    HMODULE in = NULL; wchar_t w[300] = L"?"; GetModuleHandleExW(GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS | GET_MODULE_HANDLE_EX_FLAG_UNCHANGED_REFCOUNT, e->ExceptionRecord->ExceptionAddress, &in); if (in) GetModuleFileNameW(in, w, 300);
    k += snprintf(s + k, sizeof(s) - k, "\nFELL %08lx at %ls+%llx, address %llx;", c, w, (unsigned long long)((uintptr_t)e->ExceptionRecord->ExceptionAddress - (uintptr_t)in), (unsigned long long)e->ExceptionRecord->ExceptionInformation[1]);
#ifdef _M_X64
    for (; n < 30 && x.Rip; n++) { DWORD64 b; PRUNTIME_FUNCTION f = RtlLookupFunctionEntry(x.Rip, &b, NULL); HMODULE m = NULL; GetModuleHandleExW(6, (LPCWSTR)(uintptr_t)x.Rip, &m); k += snprintf(s + k, sizeof(s) - k, " %s%llx", m == me ? "" : "~", (unsigned long long)(x.Rip - (uintptr_t)m)); PVOID h; DWORD64 fr;
        if (f) RtlVirtualUnwind(UNW_FLAG_NHANDLER, b, x.Rip, f, &x, &h, &fr, NULL); else { x.Rip = *(DWORD64 *)x.Rsp; x.Rsp += 8; } }
#endif
    (void)at; s[k++] = '\n'; DWORD d; WriteFile(GetStdHandle(STD_ERROR_HANDLE), s, k, &d, NULL); TerminateProcess(GetCurrentProcess(), 99); return EXCEPTION_CONTINUE_SEARCH;
}
// Nobody moves the mouse of a runner, and OLE asks a drag's source again only when input comes.
static DWORD WINAPI nudge(void *x) { (void)x; for (;;) { mouse_event(MOUSEEVENTF_MOVE, 0, 0, 0, 0); Sleep(100); } }
__attribute__((constructor)) static void begin(void) { setvbuf(stdout, NULL, _IONBF, 0); AddVectoredExceptionHandler(1, fell); CloseHandle(CreateThread(NULL, 0, nudge, NULL, 0, NULL)); }

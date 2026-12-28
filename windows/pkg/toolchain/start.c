// What Microsoft's msvcrt.lib, vcruntime.lib and legacy_stdio_definitions.lib give a program, as far as a Blood program needs it, so that
// one can be linked on Linux: that part of Visual Studio is not in the SDK's packages and its host is closed to us (reports/windows/tools.md).
// The C library itself is Windows' own (ucrtbase.dll). With this no program of ours needs the "Visual C++ Redistributable".
// NOT for a release without thought: on a Windows machine with Visual Studio link Microsoft's instead (build.sh does not use this there).
#include <windows.h>
#include <stdarg.h>
#include <stdint.h>
#include <stdio.h>

int _fltused = 0x9875;

// Thread-local storage: the directory the linker looks for by this name, around the program's .tls$ sections.
ULONG _tls_index = 0;
#pragma section(".tls", read, write)
#pragma section(".tls$ZZZ", read, write)
#pragma section(".CRT$XLA", read)
#pragma section(".CRT$XLZ", read)
#pragma section(".CRT$XIA", read)
#pragma section(".CRT$XIZ", read)
#pragma section(".CRT$XCA", read)
#pragma section(".CRT$XCZ", read)
#pragma section(".rdata$T", read)
__declspec(allocate(".tls")) char _tls_start = 0;
__declspec(allocate(".tls$ZZZ")) char _tls_end = 0;
__declspec(allocate(".CRT$XLA")) PIMAGE_TLS_CALLBACK __xl_a = 0;
__declspec(allocate(".CRT$XLZ")) PIMAGE_TLS_CALLBACK __xl_z = 0;
__declspec(allocate(".rdata$T")) const IMAGE_TLS_DIRECTORY64 _tls_used = {
    (ULONGLONG)&_tls_start, (ULONGLONG)&_tls_end, (ULONGLONG)&_tls_index, (ULONGLONG)(&__xl_a + 1), 0, {0},
};

typedef int (__cdecl *init_i)(void);
typedef void (__cdecl *init_v)(void);
__declspec(allocate(".CRT$XIA")) init_i __xi_a = 0;
__declspec(allocate(".CRT$XIZ")) init_i __xi_z = 0;
__declspec(allocate(".CRT$XCA")) init_v __xc_a = 0;
__declspec(allocate(".CRT$XCZ")) init_v __xc_z = 0;

// The stack cookie of /GS code. Blood's own code has none; C beside it may.
uintptr_t __security_cookie = 0x00002B992DDFA232ull;
void __security_check_cookie(uintptr_t v) { if (v != __security_cookie) __fastfail(2 /* FAST_FAIL_STACK_COOKIE_CHECK_FAILURE */); }

int __cdecl _configure_narrow_argv(int);
int __cdecl _initialize_narrow_environment(void);
char **__cdecl _get_initial_narrow_environment(void);
int *__cdecl __p___argc(void);
char ***__cdecl __p___argv(void);
void __cdecl _set_app_type(int);
int __cdecl _initterm_e(init_i *, init_i *);
void __cdecl _initterm(init_v *, init_v *);
__declspec(noreturn) void __cdecl exit(int);
int main(int, char **, char **);

int __cdecl _crt_atexit(void (__cdecl *)(void));
int __cdecl atexit(void (__cdecl *f)(void)) { return _crt_atexit(f); }

static void begin(int kind) {
    LARGE_INTEGER t; QueryPerformanceCounter(&t);
    uintptr_t c = (uintptr_t)t.QuadPart ^ ((uintptr_t)GetCurrentProcessId() << 32) ^ (uintptr_t)GetCurrentThreadId() ^ (uintptr_t)&t;
    __security_cookie = (c & 0x0000FFFFFFFFFFFFull) | 1;
    _set_app_type(kind);
    if (_initterm_e(&__xi_a, &__xi_z) != 0) ExitProcess(255);
    _configure_narrow_argv(1); _initialize_narrow_environment();
    _initterm(&__xc_a, &__xc_z);
    exit(main(*__p___argc(), *__p___argv(), _get_initial_narrow_environment()));
}
__attribute__((no_stack_protector)) void mainCRTStartup(void) { begin(1); }
__attribute__((no_stack_protector)) void WinMainCRTStartup(void) { begin(2); }
__attribute__((no_stack_protector)) BOOL WINAPI _DllMainCRTStartup(HINSTANCE h, DWORD why, LPVOID r) { (void)h; (void)why; (void)r; return TRUE; }

// Touches each page of a large frame.
#if defined(__aarch64__)
// A sixteenth of the bytes in x15; x16 and x17 alone are free.
__asm__(".globl __chkstk\n__chkstk:\n lsl x16, x15, #4\n mov x17, sp\n1: sub x17, x17, #4096\n subs x16, x16, #4096\n ldr xzr, [x17]\n b.gt 1b\n ret\n");
#else
// Bytes in rax; every register stays as it is.
__asm__(".globl __chkstk\n__chkstk:\n push %rcx\n push %rax\n cmp $0x1000,%rax\n lea 24(%rsp),%rcx\n jb 2f\n"
        "1: sub $0x1000,%rcx\n orq $0,(%rcx)\n sub $0x1000,%rax\n cmp $0x1000,%rax\n ja 1b\n"
        "2: sub %rax,%rcx\n orq $0,(%rcx)\n pop %rax\n pop %rcx\n ret\n");
#endif

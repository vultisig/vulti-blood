#!/usr/bin/env python3
"""test_win.py test.c > test_win.c     mac/blood-ffi's test with its one thread made by Windows (512 KiB of stack, as there), and its input read as bytes.
The runtime's names have no prefix of the library's here: COFF linkers have no --rt-prefix."""
import sys
t = open(sys.argv[1]).read()
def once(a, b):
    global t
    assert t.count(a) == 1, a
    t = t.replace(a, b)
once("#include <pthread.h>\n", "#include <windows.h>\n#include <malloc.h>\n#undef small\n#include <fcntl.h>\n#include <io.h>\n#define vulti_blood_thread_enter blood_thread_enter\n"
     "#define vulti_blood_thread_leave blood_thread_leave\n#define vulti_blood_last_trap_code blood_last_trap_code\n")
once("static _Alignas(65536) uint8_t stack[STACK];\n", "")
once("static void *on_small_stack(void *r) { *(int *)r = run(); return r; }", """static size_t deepest;
/* Paints the free part of this thread's stack, down to `low`; below that are the pages Windows keeps to tell of an overflow. */
static __declspec(noinline) void paint(uint8_t *low) { uint8_t here; size_t n = (size_t)(&here - low) - 4096; volatile uint8_t *p = _alloca(n); for (size_t i = n; i--;) p[i] = 0xA5; }
static DWORD WINAPI on_small_stack(LPVOID r) {
    ULONG_PTR low, high; GetCurrentThreadStackLimits(&low, &high);
    uint8_t *from = (uint8_t *)low + 32768;
    paint(from);
    *(int *)r = run();
    while ((ULONG_PTR)from < high && *from != 0xA5) from++;
    while ((ULONG_PTR)from < high && *from == 0xA5) from++;
    deepest = high - (ULONG_PTR)from; return 0;
}""")
# Blood's std draws by BCryptGenRandom on Windows, where it draws by getentropy on the other systems: the case's bytes for both.
once("typedef struct { const uint8_t *p, *end; } R;", "LONG __stdcall BCryptGenRandom(void *alg, uint8_t *to, ULONG n, ULONG flags) { (void)alg; (void)flags; return getentropy(to, n); }\ntypedef struct { const uint8_t *p, *end; } R;")
once("pthread_t t; pthread_attr_t a;", "_setmode(0, _O_BINARY);")
once("setvbuf(stdout, NULL, _IOLBF, 0);", "setvbuf(stdout, NULL, _IONBF, 0);")
once("    memset(stack, 0xA5, STACK);\n    pthread_attr_init(&a);\n", "")
once("if (pthread_attr_setstack(&a, stack, STACK) || pthread_create(&t, &a, on_small_stack, &r) || pthread_join(t, NULL)) return 2;",
     "HANDLE t = CreateThread(NULL, STACK, on_small_stack, &r, STACK_SIZE_PARAM_IS_A_RESERVATION, NULL); if (!t || WaitForSingleObject(t, INFINITE)) return 2;")
once("    size_t unused = 0; while (unused < STACK && stack[unused] == 0xA5) unused++;\n", "")
once("(STACK - unused + 1023) / 1024", "(deepest + 1023) / 1024")
sys.stdout.write(t)

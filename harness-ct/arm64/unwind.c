/* In place of GCC's libgcc_s, which was not to be downloaded: no unwinding. A
   panic prints its message and the process ends, so a failing test still fails;
   the tests after it in that program do not run. */
#include <stddef.h>
#include <stdint.h>
int _Unwind_RaiseException(void *e) { return 9; }              /* _URC_FAILURE: Rust then aborts */
void _Unwind_Resume(void *e) { __builtin_trap(); }
void _Unwind_DeleteException(void *e) {}
int _Unwind_Backtrace(void *f, void *a) { return 5; }          /* end of stack */
uintptr_t _Unwind_GetIP(void *c) { return 0; }
uintptr_t _Unwind_GetIPInfo(void *c, int *b) { *b = 0; return 0; }
uintptr_t _Unwind_GetCFA(void *c) { return 0; }
uintptr_t _Unwind_GetLanguageSpecificData(void *c) { return 0; }
uintptr_t _Unwind_GetRegionStart(void *c) { return 0; }
uintptr_t _Unwind_GetTextRelBase(void *c) { return 0; }
uintptr_t _Unwind_GetDataRelBase(void *c) { return 0; }
void _Unwind_SetGR(void *c, int r, uintptr_t v) {}
void _Unwind_SetIP(void *c, uintptr_t v) {}
void *_Unwind_FindEnclosingFunction(void *p) { return NULL; }

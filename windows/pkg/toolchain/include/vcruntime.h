// The few names the SDK's own headers take from Visual Studio's vcruntime.h (not in the SDK's packages). For clang on another system.
#pragma once
#include <vadefs.h>
#include <sal.h>
#define _CRTIMP __declspec(dllimport)
#define __CRTDECL __cdecl
#define __CLRCALL_OR_CDECL __cdecl
#define __CLRCALL_PURE_OR_CDECL __cdecl
#define _VCRTIMP
#define _VCRT_BUILD_NO
#define _MRTIMP
#define _CRT_BEGIN_C_HEADER
#define _CRT_END_C_HEADER
#define _CRT_STRINGIZE_(x) #x
#define _CRT_STRINGIZE(x) _CRT_STRINGIZE_(x)
#define _CRT_WIDE_(s) L##s
#define _CRT_WIDE(s) _CRT_WIDE_(s)
#define _CRT_CONCATENATE_(a, b) a##b
#define _CRT_CONCATENATE(a, b) _CRT_CONCATENATE_(a, b)
#define _CRT_UNPARENTHESIZE_(...) __VA_ARGS__
#define _CRT_UNPARENTHESIZE(...) _CRT_UNPARENTHESIZE_ __VA_ARGS__
#define _CRT_DEPRECATE_TEXT(t)
#define _CRT_INSECURE_DEPRECATE(r)
#define _CRT_INSECURE_DEPRECATE_MEMORY(r)
#define _CRT_WARN_DEPRECATED_POINTER(...)
#define _CRTNOALIAS __declspec(noalias)
#define _CRTRESTRICT __declspec(restrict)
#define _VCRTNOALIAS __declspec(noalias)
#define _VCRTRESTRICT __declspec(restrict)
#define _CRT_ALIGN(x) __declspec(align(x))
#define _CRT_SECURE_NO_WARNINGS
#define _VCRT_COMPILER_PREPROCESSOR 1
#define _CRT_HAS_CXX17 0
#define _CRT_HAS_C11 1
#define _HAS_NODISCARD 0
#define _NODISCARD
#define _CONST_RETURN
#define _VCRT_ALLOCATOR
#define _STATIC_ASSERT(e) _Static_assert(e, #e)
#define _countof(a) (sizeof(a) / sizeof((a)[0]))
#ifndef _SIZE_T_DEFINED
#define _SIZE_T_DEFINED
typedef unsigned long long size_t;
typedef long long ptrdiff_t, intptr_t;
#endif
#ifndef _WCHAR_T_DEFINED
#define _WCHAR_T_DEFINED
typedef unsigned short wchar_t;
#endif
#ifndef NULL
#define NULL ((void *)0)
#endif
typedef _Bool __vcrt_bool;

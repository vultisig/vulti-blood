// Asked for by clang's intrin.h on arm64. Nothing here jumps: a program of ours that does needs the C library's own.
#pragma once
typedef unsigned long long jmp_buf[32];

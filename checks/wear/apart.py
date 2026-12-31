#!/usr/bin/env python3
"""The library's calls on a stack of their own, for the programs that search the memory (residue.sh).

    apart.py ARCH NM PROGRAM.o OUT.s            a wrapper (--wrap) for each vb_mac_* the program calls; prints the linker's flags
    apart.py patch IN.c OUT.c                   the program's search told where that stack and the registers are

Those programs open /proc/self/maps on the stack that the call just left, and so may write over what they look for. A wrapper changes to `vb_deep`,
calls, puts the registers down in `vb_regs` as the call left them, clears the vector ones, and changes back: nothing but the next call uses that
stack. What lies there counts as "on the stack". Registers are said beside it, for pieces of 8 bytes (residue.c: of 16), by the programs whose
patterns allow it. They are cleared because the next C function with a variable number of arguments, sscanf in the search itself, puts them on the
stack: a secret that a call leaves in one does get into memory, by another way than this looks for. Of two calls at once the second stays on its
own thread's stack. TESTS ONLY.
"""
import re, subprocess, sys

DEEP, ARGS = 1 << 19, 16      # words copied for a call with more arguments than registers


def arm(n):
    q = "".join(f" stp q{i}, q{i + 1}, [x16, {16 * i}]\n" for i in range(0, 32, 2))
    x = "".join(f" stp x{i}, x{i + 1}, [x16, {8 * i}]\n" for i in range(0, 16, 2))
    z = "".join(f" movi v{i}.2d, 0\n" for i in (*range(8), *range(16, 32)))
    c = "".join(f" ldr x9, [x17, {8 * i}]\n str x9, [sp, {8 * i}]\n" for i in range(ARGS))
    at = lambda s: f" adrp x16, {s}\n add x16, x16, :lo12:{s}\n"
    return (f" .globl __wrap_{n}\n .type __wrap_{n}, %function\n__wrap_{n}:\n{at('vb_busy')} mov w17, 1\n1: ldaxr w9, [x16]\n cbnz w9, 2f\n stlxr w9, w17, [x16]\n cbnz w9, 1b\n b 3f\n"
            f"2: clrex\n b __real_{n}\n3:\n{at('vb_save')} mov x17, sp\n stp x17, x30, [x16]\n{at('vb_top')} mov sp, x16\n{c}"
            f" bl __real_{n}\n{at('vb_regs')}{q}{z} add x16, x16, 512\n{x}{at('vb_save')} ldp x17, x30, [x16]\n mov sp, x17\n{at('vb_busy')} stlr wzr, [x16]\n ret\n")


def arm32(n):
    at = lambda s: f" movw r12, #:lower16:({s} - (9f + 8))\n movt r12, #:upper16:({s} - (9f + 8))\n9: add r12, pc, r12\n"
    c = "".join(f" ldr r6, [r5, {4 * i}]\n str r6, [sp, {4 * i}]\n" for i in range(ARGS))
    z = "".join(f" vmov.i8 q{i}, 0\n" for i in (*range(4), *range(8, 16)))
    return (f" .globl __wrap_{n}\n .type __wrap_{n}, %function\n__wrap_{n}:\n push {{r4, r5, r6, lr}}\n{at('vb_busy')} mov r5, 1\n1: ldrex r4, [r12]\n cmp r4, 0\n bne 2f\n"
            f" strex r4, r5, [r12]\n cmp r4, 0\n bne 1b\n dmb ish\n b 3f\n2: clrex\n pop {{r4, r5, r6, lr}}\n b __real_{n}\n3:\n{at('vb_save')} str sp, [r12]\n add r5, sp, 16\n"
            f"{at('vb_top')} mov sp, r12\n{c} bl __real_{n}\n{at('vb_regs')} vstmia r12!, {{d0-d15}}\n vstmia r12!, {{d16-d31}}\n{z} add r12, r12, 256\n stm r12, {{r0-r3, lr}}\n"
            f"{at('vb_save')} ldr sp, [r12]\n{at('vb_busy')} mov r4, 0\n dmb ish\n str r4, [r12]\n pop {{r4, r5, r6, pc}}\n")


def intel(n):
    c = "".join(f" movq {8 + 8 * i}(%rsp), %r10\n movq %r10, {8 * i}(%r11)\n" for i in range(ARGS))
    v = "".join(f" movdqu %xmm{i}, {16 * i}+vb_regs(%rip)\n" for i in range(16))
    z = "".join(f" pxor %xmm{i}, %xmm{i}\n" for i in range(16))
    g = "".join(f" movq %{r}, {512 + 8 * i}+vb_regs(%rip)\n" for i, r in enumerate("rcx rdx rsi rdi r8 r9 r10 r11".split()))
    return (f" .globl __wrap_{n}\n .type __wrap_{n}, @function\n__wrap_{n}:\n movl $1, %r10d\n xchgl %r10d, vb_busy(%rip)\n testl %r10d, %r10d\n jnz __real_{n}\n"
            f" movq %rsp, vb_save(%rip)\n leaq vb_top(%rip), %r11\n{c} movq %r11, %rsp\n"
            f" call __real_{n}\n{v}{z}{g} movq vb_save(%rip), %rsp\n movl $0, vb_busy(%rip)\n ret\n")


if sys.argv[1] == "patch":
    s = open(sys.argv[2]).read()
    h = "residue_look.h"
    if f'#include "{h}"' in s:
        s = s.replace(f'#include "{h}"', open(sys.argv[2].rsplit("/", 1)[0] + "/" + h).read())
    def put(was, now, most=1):
        global s
        assert 1 <= s.count(was) <= most, was
        s = s.replace(was, now)
    if "is_stack ?" in s:
        put("is_stack ?", "(is_stack || DEEP_(p)) ?")
    else:
        put("if (is) r.on++;", "if (is || DEEP_(p)) r.on++;")                      # residue_calls: many small calls, each from a clean stack
        put("static void clean(void) {", "static void clean(void) { memset(vb_deep + 4096, 0, DEEP); memset(vb_regs, 0, 1024);")
    put("if (i == 16)", "if (i == 16 && !REGS_(p))")
    if "stack[k], what[k]" in s or "what[k], heap[k], stack[k]" in s:
        put('puts(all ? "" : " nothing");', """for (int k = 0; k < kinds; k++) { int c = 0; for (int i = 0; i + 8 <= 640; i++) for (int half = 0; half < 16; half += 8) { int j = 0; while (j < 8 && (vb_regs[i + j] ^ MASK) == want[k][half + j]) j++; c += j == 8; }
        if (c) printf(" {%s: %d in registers}", what[k], c); }
    puts(all ? "" : " nothing");""")
    if "secret(s, at + i)" in s:                                                        # residue.c
        put('printf("  %-44s %3d off the stack, %3d on it\\n", when, heap, stack);', """int q = 0;
    for (int i = 0; i + 16 <= 512; i += 16) for (int at = 0; at + 16 <= LEN; at += 8) { int j = 0; while (j < 16 && vb_regs[i + j] == secret(s, at + j)) j++; q += j == 16; }
    printf("  %-44s %3d off the stack, %3d on it", when, heap, stack); if (q) printf(" {%d in registers}", q); puts("");""")
    s = f"""#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#define DEEP {DEEP}
#define DEEP_(p) ((p) >= vb_deep && (p) < vb_deep + 4096 + DEEP)
#define REGS_(p) ((p) + 16 > vb_regs && (p) < vb_regs + 1024)
extern uint8_t vb_deep[], vb_regs[];
__attribute__((constructor)) static void guard_(void) {{ if (mprotect(vb_deep, 4096, PROT_NONE)) abort(); }}      /* a call that goes deeper stops the program */
#line 1
""" + s
    open(sys.argv[3], "w").write(s)
else:
    arch, nm, obj, out = sys.argv[1:]
    names = sorted(set(re.findall(r" U (vb_mac_\w+)", subprocess.run([nm, obj], check=True, capture_output=True, text=True).stdout)))
    assert names
    one = {"aarch64": arm, "arm": arm32, "x86_64": intel}[arch]
    open(out, "w").write((" .syntax unified\n .arm\n .fpu neon\n" if arch == "arm" else "") + " .bss\n .balign 4096\n .globl vb_deep\nvb_deep: .zero %d\n .globl vb_top\nvb_top: .zero 4096\n .globl vb_regs\nvb_regs: .zero 1024\nvb_save: .zero 64\nvb_busy: .zero 64\n .text\n .balign 16\n" % (DEEP + 4096)
                         + "".join(map(one, names)) + ' .section .note.GNU-stack,"",%progbits\n')
    print(" ".join(f"-Wl,--wrap={n}" for n in names))

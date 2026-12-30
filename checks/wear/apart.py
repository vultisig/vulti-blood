#!/usr/bin/env python3
"""The library's calls on a stack of their own, for the programs that search the memory (residue.sh).

    apart.py ARCH NM PROGRAM.o OUT.s            a wrapper (--wrap) for each vb_mac_* the program calls; prints the linker's flags
    apart.py patch IN.c OUT.c                   the program's search told where that stack and the registers are

Those programs open /proc/self/maps on the stack that the call just left, and so may write over what they look for. A wrapper changes to `vb_deep`,
calls, puts the registers down in `vb_regs` as the call left them, and changes back: nothing but the next call uses that stack. What lies there
counts as "on the stack"; registers are said beside it, for pieces of 8 bytes. TESTS ONLY.
"""
import re, subprocess, sys

DEEP, ARGS = 1 << 20, 8      # words copied for a call with more arguments than registers


def arm(n):
    q = "".join(f" stp q{i}, q{i + 1}, [x16, {16 * i}]\n" for i in range(0, 32, 2))
    x = "".join(f" stp x{i}, x{i + 1}, [x16, {8 * i}]\n" for i in range(0, 16, 2))
    c = "".join(f" ldr x9, [x17, {8 * i}]\n str x9, [sp, {8 * i}]\n" for i in range(ARGS))
    at = lambda s: f" adrp x16, {s}\n add x16, x16, :lo12:{s}\n"
    return (f" .globl __wrap_{n}\n .type __wrap_{n}, %function\n__wrap_{n}:\n{at('vb_save')} mov x17, sp\n stp x17, x30, [x16]\n{at('vb_top')} mov sp, x16\n{c}"
            f" bl __real_{n}\n{at('vb_regs')}{q} add x16, x16, 512\n{x}{at('vb_save')} ldp x17, x30, [x16]\n mov sp, x17\n ret\n")


def intel(n):
    c = "".join(f" movq {8 + 8 * i}(%rsp), %r10\n movq %r10, {8 * i}(%r11)\n" for i in range(ARGS))
    v = "".join(f" movdqu %xmm{i}, {16 * i}+vb_regs(%rip)\n" for i in range(16))
    g = "".join(f" movq %{r}, {512 + 8 * i}+vb_regs(%rip)\n" for i, r in enumerate("rcx rdx rsi rdi r8 r9 r10 r11".split()))
    return (f" .globl __wrap_{n}\n .type __wrap_{n}, @function\n__wrap_{n}:\n movq %rsp, vb_save(%rip)\n leaq vb_top(%rip), %r11\n{c} movq %r11, %rsp\n"
            f" call __real_{n}\n{v}{g} movq vb_save(%rip), %rsp\n ret\n")


if sys.argv[1] == "patch":
    s = open(sys.argv[2]).read()
    h = "residue_look.h"
    if f'#include "{h}"' in s:
        s = s.replace(f'#include "{h}"', open(sys.argv[2].rsplit("/", 1)[0] + "/" + h).read())
    def put(was, now):
        global s
        assert s.count(was) == 1, was
        s = s.replace(was, now)
    put("static int look(const char *when) {", f"""extern uint8_t vb_deep[], vb_regs[];
static int look(const char *when) {{""")
    put("(is_stack ? stack : heap)[k]++;", f"if (p + 16 <= vb_regs || p >= vb_regs + 1024) (is_stack || (p >= vb_deep && p < vb_deep + {DEEP}) ? stack : heap)[k]++;")
    put('puts(all ? "" : " nothing");', """for (int k = 0; k < kinds; k++) { int c = 0; for (int i = 0; i + 8 <= 640; i++) for (int half = 0; half < 16; half += 8) { int j = 0; while (j < 8 && (vb_regs[i + j] ^ MASK) == want[k][half + j]) j++; c += j == 8; }
        if (c) printf(" {%s: %d in registers}", what[k], c); }
    puts(all ? "" : " nothing");""")
    open(sys.argv[3], "w").write(s)
else:
    arch, nm, obj, out = sys.argv[1:]
    names = sorted(set(re.findall(r" U (vb_mac_\w+)", subprocess.run([nm, obj], check=True, capture_output=True, text=True).stdout)))
    assert names
    one = {"aarch64": arm, "x86_64": intel}[arch]
    open(out, "w").write(" .bss\n .balign 4096\n .globl vb_deep\nvb_deep: .zero %d\n .globl vb_top\nvb_top: .zero 4096\n .globl vb_regs\nvb_regs: .zero 1024\nvb_save: .zero 64\n .text\n .balign 16\n" % DEEP
                         + "".join(map(one, names)) + ' .section .note.GNU-stack,"",%progbits\n')
    print(" ".join(f"-Wl,--wrap={n}" for n in names))

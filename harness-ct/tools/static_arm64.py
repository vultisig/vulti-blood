#!/usr/bin/env python3
"""The static half of the review for AArch64, on a static library that Blood
built (nothing is run, so it needs no arm64 machine):
    blood build <port> --release --emit staticlib --target aarch64-unknown-linux-gnu -o lib.a
    python3 -I harness-ct/tools/static_arm64.py <port> <lib.a>... [--show <function>]
For every function of the port: instructions, conditional branches, divisions,
memory operands with an index register, and selects, one column a library.
--show prints each branch and indexed access of a function with the four
instructions before it, for reading: here nothing says which of them depend
on a secret, as valgrind does on x86-64."""
import collections, re, subprocess, sys
args = sys.argv[1:]; show = None
if "--show" in args: i = args.index("--show"); show = args[i + 1]; del args[i:i + 2]
port, libs = args[0], args[1:]
KIND = [("branch", re.compile(r"^(b\.\w+|cbn?z|tbn?z)\b")), ("div", re.compile(r"^[us]div\b")),
        ("indexed", re.compile(r"\[[xsp0-9]+, [xw]\d")), ("select", re.compile(r"^(csel|csinc|csinv|csneg|cset|csetm|cinc|cneg|cinv)\b"))]
table = collections.OrderedDict()
for n, lib in enumerate(libs):
    out = subprocess.run(["llvm-objdump", "-dr", "--no-show-raw-insn", lib], stdout=subprocess.PIPE, text=True, check=True).stdout
    name, back = None, []
    for l in out.splitlines():
        m = re.match(r"^[0-9a-f]+ <(.+)>:$", l)
        if m:
            f = re.match(r"blood\$" + port + "_" + port + r"\.(.+)\$[0-9a-f]{32}$", m[1])
            name, back = f and f[1], []
            if name: table.setdefault(name, [None] * len(libs))[n] = collections.Counter()
            continue
        m = re.match(r"^\s*([0-9a-f]+):\s+(\S.*)$", l)
        if not name or not m or m[2].startswith("R_AARCH64"): continue
        ins = re.sub(r"\s+", " ", re.sub(r"<.*", "", m[2])).strip()
        c = table[name][n]; c["all"] += 1
        for k, r in KIND:
            if r.search(ins):
                c[k] += 1
                if name == show and k in ("branch", "indexed", "div"): print(f"{n} +{m[1]} {k}: " + " | ".join(back[-4:] + [ins]))
        back.append(ins)
if not show:
    print("function | " + " | ".join(f"{l.rsplit('/', 1)[-1]}: instructions, branches / divisions / indexed / selects" for l in libs))
    for f, v in sorted(table.items()):
        print(f + " | " + " | ".join("inlined" if c is None else f"{c['all']}, {c['branch']} / {c['div']} / {c['indexed']} / {c['select']}" for c in v))

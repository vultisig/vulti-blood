#!/usr/bin/env python3
"""Fails if a function of a port has more conditional branches (or any
division) than it is allowed: a guard against the optimiser turning a choice
written with masks into a branch on a secret, as it did in the safegcd
inversion (reports/fork/select-to-branch.md). Every allowed branch is a loop
counter or a public test, read by hand once; a new one must be read again.

    python3 -I harness-ct/tools/branch_budget.py <port> <library.a>...

A listed function that is not in the library (inlined) also fails: its code
is in a caller and must be read there. Exit 1 if anything fails."""
import re, subprocess, sys

# function: conditional branches allowed, and what they are.
BUDGET = {
    "p384": {
        "lt": (0, ""),
        "fmul": (0, ""), "fsqr": (0, ""), "qmul": (0, ""),
        "from_mont_p": (0, ""), "from_mont_n": (0, ""),
        "madd": (0, ""), "mneg": (0, ""),
        "divsteps": (1, "the 62 steps"),
        "invert_p": (1, "the 15 rounds"), "invert_n": (1, "the 15 rounds"),
        "add": (0, ""), "double": (0, ""),
        "add_base": (1, "the 8 points of a row, where not unrolled"),
        "mul_base": (5, "recoding loop and the 4 passes over 24 rows"),
        "mul": (3, "table, windows, limbs"),
        "point_eq": (0, ""), "times": (0, ""), "times_base": (0, ""),
        "Scalar.sub": (0, ""), "Scalar.eq": (0, ""),
    },
    "p256": {
        "lt": (0, ""),
        "fp_mul": (0, ""), "fp_sqr": (0, ""), "fq_mul": (0, ""), "mmul": (0, ""),
        "divsteps": (1, "the 60 steps"),
        "minv": (2, "the 10 rounds; the limbs, where not unrolled"),
        "fp_pow_sqrt": (2, "runs of squarings"), "fp_pow_c1": (1, "runs of squarings"),
        "add": (0, ""), "double": (0, ""), "add_affine": (0, ""),
        "times_16": (1, "the 4 doublings"),
        "mul_base": (7, "the two passes over the digits, the 8 points of a row, the limb edges of a digit's place"),
        "mul": (6, "windows, the 8 points of the table, the limb edges of a digit's place"),
        "point_eq": (0, ""),
        "Scalar.add": (0, ""), "Scalar.sub": (0, ""), "Scalar.mul": (0, ""), "Scalar.invert": (0, ""),
    },
}
# blood/shares holds a copy of blood/p384 (sync-copies.sh): the same budget
# (k G by the table included, since 3743bdb), but Scalar.eq, which it does not
# use and the linker leaves out.
BUDGET["shares"] = {"p384." + f: v for f, v in BUDGET["p384"].items() if f != "Scalar.eq"}

# seal3 holds blood/shares' copy, k G by the table included. Not functions of
# their own there: invert_n, point_eq, Scalar.sub, Scalar.eq (not used), and
# mul and times, inlined into seal3's `shared` (the ECDH), whose 5 branches
# were read: mul's 3 loop counters and 2 accept-or-refuse answers.
BUDGET["seal3"] = {"shares.p384." + f: v for f, v in BUDGET["p384"].items()
                   if f not in {"invert_n", "point_eq", "Scalar.sub", "Scalar.eq", "mul", "times"}}
BUDGET["seal3"]["shared"] = (5, "mul's 3 loop counters; 2 accept-or-refuse answers")
# vault3 holds the same copies, and seal3's code under vault3.seal3.
BUDGET["vault3"] = {f: v for f, v in BUDGET["seal3"].items() if f != "shared"}
# There mul is inlined into the harness's vk3_wrap (vault3.wrap's x·R):
# 27 branches read: lengths, results of calls, allocation and reference
# counts, runtime flags, the retry of a drawn r, and mul's 3 loop counters.
BUDGET["vault3"]["seam.vk3_wrap"] = (30, "read: 27 with the built-in back end, clang 3 more tests of the runtime flag word; mul's are 3 loop counters")

# The copies of blood/p256. Left out, and why no code of theirs goes unread:
# in shares, mmul (its only callers with a secret call fq_mul) and fp_pow_c1
# (hash to curve only) are not in the library.
BUDGET["shares"].update({"p256." + f: v for f, v in BUDGET["p256"].items() if f not in {"mmul", "fp_pow_c1"}})
# quick has ECDH and the public key alone: no fq_mul, point_eq or Scalar. Its
# mul_base is inlined into the harness's vq_key, whose branches were read: the
# operation asked for, lengths, results of calls, the runtime flag word, "is it
# the identity", and mul_base's loop counters and limb edges.
BUDGET["quick"] = {"p256." + f: v for f, v in BUDGET["p256"].items()
                   if f not in {"fq_mul", "mul_base", "point_eq"} and not f.startswith("Scalar.")}
BUDGET["quick"]["seam.vq_key"] = (37, "read: 26 with the built-in back end, 37 with clang: 21 of them the runtime flag word")
# vault holds blood/shares' P-384 (Scalar.eq is not used) and none of its P-256
# arithmetic. sshroot uses P-256 on public data only: no entry.
BUDGET["vault"] = {"shares.p384." + f: v for f, v in BUDGET["p384"].items() if f != "Scalar.eq"}
# sync holds them under vault's name. Not in its library, because nothing in a
# sync calls them: point_eq, Scalar.sub, Scalar.eq.
BUDGET["sync"] = {"vault.shares.p384." + f: v for f, v in BUDGET["p384"].items()
                  if f not in {"point_eq", "Scalar.sub", "Scalar.eq"}}

port, libs = sys.argv[1], sys.argv[2:]
bad = 0
for lib in libs:
    dis = subprocess.run(["objdump", "-d", "--no-show-raw-insn", lib], capture_output=True, text=True, check=True).stdout
    count, div, name = {}, {}, None
    for line in dis.splitlines():
        m = re.match(r"^[0-9a-f]+ <blood\$" + port + r"_" + port + r"\.([\w.]+)\$[0-9a-f]+>:", line)
        if m:
            name = m[1]
            count[name] = div[name] = 0
            continue
        if re.match(r"^[0-9a-f]+ <", line):
            name = None
        elif name and re.match(r"^\s+[0-9a-f]+:", line):
            ins = line.split("\t")[1].split() if "\t" in line else []
            if ins and ins[0].startswith("j") and ins[0] != "jmp" and not ins[0].startswith("jmp"):
                count[name] += 1
            if ins and re.match(r"^i?div", ins[0]):
                div[name] += 1
    print(lib)
    for f, (allowed, what) in BUDGET[port].items():
        if f not in count:
            print(f"  FAIL {f}: not in this library (inlined, or not used): read its callers")
            bad += 1
        elif count[f] > allowed or div[f]:
            print(f"  FAIL {f}: {count[f]} conditional branches, {div[f]} divisions; allowed {allowed} ({what})")
            bad += 1
        else:
            print(f"  ok   {f}: {count[f]} of {allowed}")
sys.exit(bool(bad))

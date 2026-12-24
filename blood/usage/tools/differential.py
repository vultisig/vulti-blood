#!/usr/bin/env python3
"""Blood against the Rust reference on inputs the vectors do not hold.

    python3 blood/usage/tools/differential.py [ROUNDS] [SEED]

Takes the vectors' arguments and damages them (numbers at the edges of
their types, floats, exponents, repeated keys, escapes, cut and swapped
bytes, strange nows), then asks both libraries and compares. The Rust
reference must be the release build (target/release/libvb_harness.dylib,
`cargo build --release`): in a debug build its sums panic where a release
build wraps. Exits 1 on any difference.
"""
import json
import os
import random
import sys

sys.path.insert(0, os.path.dirname(__file__))
import vectors as V

NUMS = ["0", "1", "255", "256", "4294967295", "4294967296", "4294967297", "4294966566",
        "4294967205", "18446744073709551615", "18446744073709551616", "18446744073709548015",
        "-1", "-0", "1.0", "1e2", "1E+2", "0.5", "1e308", "1e309", "01", "1e999999999999",
        "0e999999999999", "123456789012345678901234567890", "1e-400", "1.", "-", "20811",
        "20812", "20081", "20080", "1798113600", "1798117200", "1798117201", "true", "null",
        "\"7\"", "[]", "{}", "9223372036854775808", "1.5e3", "20000", "19999"]
BITS = ['"', "\\", "\\u0041", "\\ud83d\\ude00", "\\ud800", "\\n", "\x01", "\t", " ", ",", ":",
        "[", "]", "{", "}", "é", "\\/", "\\x", "\\u00", "\"a\":1,", "\"v\":2,", "\"v\":1,",
        "\"since\":5,", "\"u\":{},", "[1,{}],", "\\u0000", "\x7f", "\\u001f", "\\\""]
NOWS = [0, 1, 3599, 86399, 86400, 63072000, 1798113600, 2**32 * 86400 - 1, 2**32 * 86400,
        2**32 * 86400 + 5, 2**64 - 1, 2**64 - 3600, 2**64 - 3601, 2**63, 4294967295 * 86400,
        (2**32 - 730) * 86400, (2**32 - 90) * 86400, (2**32 - 1) * 86400 + 7]


def damage(rng, s):
    import re
    for _ in range(rng.randint(1, 3)):
        k = rng.randint(0, 7)
        nums = list(re.finditer(r"-?\d+", s))
        if k <= 2 and nums:
            m = rng.choice(nums)
            s = s[:m.start()] + rng.choice(NUMS) + s[m.end():]
        elif k == 3 and s:
            i = rng.randrange(len(s))
            s = s[:i] + rng.choice(BITS) + s[i:]
        elif k == 4 and s:
            i = rng.randrange(len(s))
            s = s[:i] + s[i + rng.randint(1, 3):]
        elif k == 5 and len(s) > 2:
            i, j = sorted(rng.sample(range(len(s)), 2))
            s = s[:i] + s[j:] + s[i:j] if rng.random() < 0.3 else s[:i] + s[i:j] * 2 + s[j:]
        elif k == 6 and nums:
            m = rng.choice(nums)
            s = s[:m.start()] + str(int(m.group()) + rng.choice([-1, 1, 730, -730, 90, 3600])) + s[m.end():]
        elif k == 7:
            s = rng.choice([s.strip(), " " + s + "\n", s + "x", "[" + s + "]", s[: len(s) // 2]])
    return s


def main():
    rounds = int(sys.argv[1]) if len(sys.argv) > 1 else 20000
    seed = int(sys.argv[2]) if len(sys.argv) > 2 else 1
    rng = random.Random(seed)
    blood = V.load(os.path.join(V.ROOT, "target", "blood", "libvb_usage.dylib"))
    rust = V.load(os.path.join(V.ROOT, "target", "release", "libvb_harness.dylib"))
    cases = [json.loads(l) for l in open(os.path.join(V.ROOT, "vectors", "usage.jsonl"))]
    # The big generated cases cost time and teach little once damaged.
    cases = [c for c in cases if sum(len(v) for v in c["args"].values() if isinstance(v, str)) < 6000]
    same = some = diff = 0
    for n in range(rounds):
        c = rng.choice(cases)
        args = dict(c["args"])
        for k, v in list(args.items()):
            if k == "now":
                if rng.random() < 0.3:
                    args[k] = rng.choice(NOWS + [v + rng.choice([-86400, 86400, 3600, 730 * 86400])]) % 2**64
            elif rng.random() < 0.7:
                args[k] = damage(rng, v)
        try:
            for v in args.values():
                if isinstance(v, str):
                    v.encode("utf-8")
        except UnicodeEncodeError:
            continue
        want = V.call(*rust, c["op"], args)
        try:
            got = V.call(*blood, c["op"], args)
        except V.Trap as e:
            got = "<%s>" % e
        if got == want:
            same += 1
            some += want is not None
        else:
            diff += 1
            if diff <= 5:
                print("round %d (%s) differs\n  args: %s\n  rust:  %s\n  blood: %s" % (
                    n, c["op"], json.dumps(args)[:1500], str(want)[:400], str(got)[:400]))
    print("differential: %d the same (%d with a result), %d differ, seed %d" % (same, some, diff, seed))
    sys.exit(0 if diff == 0 else 1)


if __name__ == "__main__":
    main()

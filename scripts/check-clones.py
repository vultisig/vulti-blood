#!/usr/bin/env python3
"""Says where a value that may hold a secret text is copied with `.clone()`, `.to_owned()` or
`..._cloned(`, in the packages that hold vault entries. Blood puts a text of up to 23 bytes that it
clones into the copy itself, and every move of that leaves the bytes behind (blood/merge/entry.blood,
"copying"): use `twin()` or `own()`. Fails when there is one that is not in PLAIN (the last name
before the call: a field or local that holds no secret) or in check-clones.known (lines that
were read; --write makes it again, for someone who has read every line it adds).

    python3 -I scripts/check-clones.py [package ...]"""
import glob, os, re, sys
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PLAIN = set("""id host username user record label issuer account name mime blob key_id
    login_url second_factor edit_of alt_hosts changes stamps rp_id domain site home code_host user_name user_display_name
    passkey credential_id user_handle key keys lists ids LABELS FIELDS STAMPED entry words collapsed normalized
    batch value lower file tag""".split())  # passkey: its texts are none that is wiped, its key lies in a Vec
KNOWN = set(open(os.path.join(root, "scripts/check-clones.known")).read().splitlines()) if "--write" not in sys.argv else set()
CALL = re.compile(r"((?:[A-Za-z_][A-Za-z0-9_]*(?:\[[^\]]*\]|\([^()]*\))*\.)*[A-Za-z_][A-Za-z0-9_]*(?:\[[^\]]*\]|\([^()]*\))*)\??\.(clone\(\)|to_owned\(\)|(?:keys|values|entries)_cloned\()")
bad, read = 0, set()
for pkg in [a for a in sys.argv[1:] if a != "--write"] or ["merge", "vault", "sync", "quick", "passkey", "actlog", "device"]:
    for path in sorted(glob.glob(f"{root}/blood/{pkg}/*.blood")):
        name = os.path.basename(path)
        if name.endswith("_tests.blood") or open(path).readline().startswith("// A COPY of"): continue
        for n, line in enumerate(open(path), 1):
            code = line.split("//")[0]
            for m in CALL.finditer(code):
                last = re.sub(r"[\[(].*", "", m[1].split(".")[-1])
                if last in PLAIN or f"{pkg}/{name}: {line.strip()}" in KNOWN: continue
                read.add(f"{pkg}/{name}: {line.strip()}")
                bad += 1; print(f"{pkg}/{name}:{n}: {line.strip()[:150]}")
if "--write" in sys.argv: open(os.path.join(root, "scripts/check-clones.known"), "w").write("\n".join(sorted(read)) + "\n"); sys.exit(print(f"{len(read)} lines written"))
print(f"{bad} to look at" if bad else "ok"); sys.exit(bool(bad))

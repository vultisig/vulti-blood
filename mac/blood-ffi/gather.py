#!/usr/bin/env python3
"""Puts the ports side by side in one package, with one copy of what several of
them carry.

  gather.py <ports folder> <package folder> [--app]

A port that stands on another has its files as copies in a namespace of its own
(harness/*/sync-copies.sh), so `cosign.shares.s384.KeyShare` and
`emergency.shares.s384.KeyShare` are two types of one text. Here such a namespace
is called by its source's name again (blood/shares's is `key_shares` here: other
ports have variables named `shares`), and a file whose text is then the same as
one that is there already is left out. Nothing else of a file is changed, and
that is checked: calling the names back gives the file as it was.
"""
import re, sys
from pathlib import Path

ports, package = map(Path, sys.argv[1:3])
# A copy's namespace and its source's. The first that fits is taken.
SAME = [
    ("cosign.shares", "key_shares"), ("cosign.seal.xchacha", "xchacha"), ("cosign.seal", "seal"),
    ("emergency.shares", "key_shares"), ("unlock.shares", "key_shares"),
    ("seal.p256", "key_shares.p256"), ("seal.xchacha", "xchacha"),
    ("sshroot.p256", "key_shares.p256"), ("sshroot.frost.edwards", "key_shares.frost.edwards"),
    ("sshroot.frost.field", "key_shares.frost.field"), ("sshroot.frost.scalar", "key_shares.frost.scalar"),
    ("vault.shares", "key_shares"), ("vault.unlock", "unlock"), ("vault.xchacha", "xchacha"),
    ("sync.vault.shares", "key_shares"), ("sync.vault.unlock", "unlock"), ("sync.vault.xchacha", "xchacha"), ("sync.vault", "vault"),
    ("pairing.shares", "key_shares"), ("pairing.mlkem", "vault.seal3.mlkem"), ("pairing.pqid", "vault.pqid"),
    # One type for a login in all of them.
    ("actlog.entry", "vault.entry"), ("actlog.text", "vault.text"), ("actlog.sites", "vault.sites"), ("actlog.sjson", "key_shares.sjson"), ("actlog.p384", "key_shares.p384"),
    ("quick.entry", "vault.entry"), ("quick.text", "vault.text"), ("quick.sites", "vault.sites"), ("quick.sjson", "key_shares.sjson"), ("quick.p256", "key_shares.p256"), ("quick.xchacha", "xchacha"),
    ("passkey.entry", "vault.entry"), ("passkey.sjson", "key_shares.sjson"), ("passkey.p256", "key_shares.p256"),
]
# For the app of blood/ui_app, which has all of the ports in one program: the readers of JSON and of texts that each port has its own copy of. The
# library is left as it is.
APP = [(f"{port}.sjson", "key_shares.sjson") for port in ("code_import", "csv", "device", "health", "item", "share", "totp")] + [
    ("item.text", "vault.text"), ("sites.text", "vault.text"), ("sync.vault.totp", "totp"), ("vault.totp", "totp"),
]
if "--app" in sys.argv[3:]: SAME = APP + SAME
MARK = "\u2060"   # In no source: it keeps a name that was called back apart until the check.


def rename(text, port, name):
    # blood/shares itself: `shares.` is always the package there, as its copies' scripts have it.
    if port == "shares":
        text = re.sub(rf"(?<![\w.{MARK}])shares(?=\.|$)", f"{MARK}shares{MARK}key_shares{MARK}", text, flags=re.M)
    # In blood/sync `vault` by itself is always a variable: the package is `sync.vault` there.
    if port == "sync" and not name.startswith("v_"):
        text = re.sub(rf"(?<![\w.{MARK}])vault(?!\w)", f"{MARK}vault{MARK}the_vault{MARK}", text)
    for old, new in SAME:
        text = re.sub(rf"(?<![\w.{MARK}]){re.escape(old)}(?![\w])", lambda m: f"{MARK}{old}{MARK}{new}{MARK}", text)
    return text


def there(text): return re.sub(f"{MARK}[^{MARK}]*{MARK}([^{MARK}]*){MARK}", r"\1", text)
def back(text): return re.sub(f"{MARK}([^{MARK}]*){MARK}[^{MARK}]*{MARK}", r"\1", text)
def code(text): return "\n".join(l for l in text.splitlines() if not l.lstrip().startswith("//") and l.strip())


seen, left, count = {}, [], 0
# The ports first that others have copies of.
order = {"shares": 0, "xchacha": 0, "seal": 1, "vault": 1}
for f in sorted((f for f in ports.rglob("*.blood") if f.is_file() and "tools" not in f.parts), key=lambda f: (order.get(f.relative_to(ports).parts[0], 2), str(f))):
    old = f.read_text()
    if MARK in old: sys.exit(f"gather: {f} has the mark")
    marked = rename(old, f.relative_to(ports).parts[0], f.name)
    if back(marked) != old: sys.exit(f"gather: {f} does not come back as it was")
    new = there(marked)
    if code(new) in seen: left.append((f, seen[code(new)])); continue
    seen[code(new)] = f
    to = package / f.relative_to(ports)
    to.parent.mkdir(parents=True, exist_ok=True)
    to.write_text(new); count += 1
print(f"gathered {count} files, {len(left)} copies left out")

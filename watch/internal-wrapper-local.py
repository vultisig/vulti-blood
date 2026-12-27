#!/usr/bin/env python3
"""The generated wrapper without the word `public`, for a target that compiles it into its OWN module (the watch app).

  watch/internal-wrapper-local.py <vulti_ffi.swift> [-o <file>]      rewrites the file in place, or writes <file>
  watch/internal-wrapper-local.py --self-test <vulti_ffi.swift>      shows that the checks below can fail

Why: Swift marks every `public` declaration "no dead strip". The linker then keeps each of the wrapper's functions
and, through it, each of the library's 331, called or not: 7.4 MB of watch program where 2.1 MB is used
(reports/handoff/ios/watch-1.md, watch-2.md). Without the word a declaration is internal to the module, which is all
the app needs, since the file is one of the target's own sources, and the linker keeps what is called.

What changes: the access word at the start of a declaration, nothing else: no name, type, body or comment.
mac/swift/App/binding.py and mac/swift/DropIn/vulti_ffi.swift stay as they are; this runs on the copy in the checkout.

It stops, changing nothing, when the file is not shaped as it expects:
  - it is not binding.py's file (its first lines say so), or it was rewritten already (then: nothing to do, exit 0);
  - a `public` stands before something that is not one of the declaration words below;
  - there is an `open` declaration, `@inlinable`, `@usableFromInline`, `@frozen` or `package` access: these mean
    something outside the module is expected to see the code;
  - after the rewrite a line still starts with an access word, or fewer than 1000 declarations were touched
    (the file has 1375 today: a file with a few would be another file).
Plain Python 3, nothing of a Mac in it.
"""
import re, sys

WORDS = "static final convenience func var let init struct enum protocol typealias class".split()
MARK = "// Access: `public` taken off {n} declarations by watch/internal-wrapper-local.py, for a target's own module.\n"
ACCESS = re.compile(r"^([ \t]*)public (?=(\w+))", re.M)


def rewrite(text):
    """The text without `public`, or a ValueError that says what is not as expected."""
    head = text[:600]
    if "mac/swift/App/binding.py" not in head: raise ValueError("this is not the file mac/swift/App/binding.py writes")
    if "internal-wrapper-local.py" in head: return None
    for bad in (r"^[ \t]*open (?:class|func|var|static)", r"@inlinable", r"@usableFromInline", r"@frozen", r"^[ \t]*package "):
        if m := re.search(bad, text, re.M): raise ValueError(f"line {text.count(chr(10), 0, m.start()) + 1} has `{m[0].strip()}`: something outside the module is meant to see it")
    for m in ACCESS.finditer(text):
        if m[2] not in WORDS: raise ValueError(f"line {text.count(chr(10), 0, m.start()) + 1}: `public {m[2]}` is no declaration this script knows")
    new, n = ACCESS.subn(r"\1", text)
    if n < 1000: raise ValueError(f"only {n} declarations had `public`: this is not the whole wrapper")
    if m := re.search(r"^[ \t]*(?:public|open)[ (]", new, re.M): raise ValueError(f"line {new.count(chr(10), 0, m.start()) + 1}: an access word is left")
    if new.count("\n") != text.count("\n") or len(text) - len(new) != n * len("public "): raise ValueError("more than the access words changed")
    at = new.index("\n", new.index("mac/swift/App/binding.py")) + 1
    return new[:at] + MARK.format(n=n) + new[at:], n


def main():
    a = sys.argv[1:]
    if a[:1] == ["--self-test"]:
        text, caught = open(a[1], encoding="utf-8").read(), 0
        broken = {
            "an open class": text.replace("public final class", "open class", 1),
            "a word it does not know": text.replace("public func", "public actor", 1),
            "@inlinable": text.replace("public func", "@inlinable public func", 1),
            "another file": "import Foundation\npublic func f() {}\n",
            "a short file": text[:20000],
            "a public left": text.replace("    public var", "    public(set) var", 1),
        }
        for name, t in broken.items():
            try: rewrite(t); print(f"NOT caught: {name}")
            except ValueError as e: caught += 1; print(f"caught: {name}: {e}")
        print(f"{caught} of {len(broken)} caught"); sys.exit(caught != len(broken))
    if not a or len(a) not in (1, 3) or (len(a) == 3 and a[1] != "-o"): sys.exit(__doc__)
    text = open(a[0], encoding="utf-8").read()
    try: done = rewrite(text)
    except ValueError as e: sys.exit(f"internal-wrapper: {a[0]}: {e}. Nothing was written.")
    if done is None:
        print("internal-wrapper: already without `public`: nothing to do"); return
    open(a[2] if len(a) == 3 else a[0], "w", encoding="utf-8").write(done[0])
    print(f"internal-wrapper: `public` taken off {done[1]} declarations")


main()

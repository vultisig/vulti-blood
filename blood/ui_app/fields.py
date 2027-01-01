#!/usr/bin/env python3
"""Every field that is put into a slot (`Stored.others`) is one that the slot is read with (core/stored.blood, `loaded`). `Stored.reads_back` refuses a save whose slot
would not be read as it was written, so a field that the reader does not name would stop every save of whoever has it. push.sh asks; fields.py [<a folder like ui_app>]."""
import pathlib, re, sys
top = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else pathlib.Path(__file__).resolve().parent)
text = {p: p.read_text() for p in sorted(top.rglob("*.blood")) if "tests" not in p.relative_to(top).parts}
space = {p: m.group(1) for p, t in text.items() if (m := re.search(r"^namespace ([\w.]+)", t, re.M))}
const = {(space.get(p), m.group(1)): m.group(2) for p, t in text.items() for m in re.finditer(r'^(?:pub )?const (\w+): str = "([^"]*)"', t, re.M)}
def value(p, word):
    """The field's name: a literal, or a constant of this file's namespace or of the one it is named with. None: neither."""
    word = word.strip().removesuffix(".clone()")
    if m := re.fullmatch(r'"([^"]*)"', word): return m.group(1)
    where, _, name = word.rpartition(".")
    return const.get((where or space.get(p), name))
reader = text[top / "core" / "stored.blood"]
lists = re.findall(r"for k in \[([^\]]*)\] \{\n\s*if d\.root\(\)\.get\(k\)", reader)
if len(lists) != 1: sys.exit("fields: the reader's list of fields is not where it was (core/stored.blood, `loaded`)")
read = {value(top / "core" / "stored.blood", w) for w in lists[0].split(",")}
bad, n = [], 0
# What puts one there: `<vault>.others.push((<field>, ...))` and `put_other(<field>, ...)`.
for p, t in text.items():
    for m in re.finditer(r"\bothers\.push\(\(([^,]+),|\bput_other\(([^,)]+),", t):
        word = (m.group(1) or m.group(2)).strip()
        line = t.count("\n", 0, m.start()) + 1
        near = t[max(0, m.start() - 160):m.start()]
        # The two that hand on what they were given: the reader itself, and `put_other`'s own push; and one that goes over a list of names.
        if word in ("k.clone()", "key.clone()") or word.startswith("mut s:"): continue
        names = [value(p, w) for w in re.findall(r"for %s in \[([^\]]*)\]" % re.escape(word), near)[-1].split(",")] if re.search(r"for %s in \[" % re.escape(word), near) else [value(p, word)]
        n += 1
        for name in names:
            if name is None: bad.append(f"{p.relative_to(top)}:{line}: which field is `{word}`?")
            elif name not in read: bad.append(f"{p.relative_to(top)}:{line}: \"{name}\" is put into a slot, and the reader does not name it")
if n < 5 or None in read: sys.exit(f"fields: {n} places found, which cannot be all" if None not in read else "fields: a name in the reader's list is not known")
if bad: sys.exit("fields: " + "\n        ".join(bad))
print(f"fields: {n} places put {len(read)} fields at the most into a slot, and it is read with each")

"""cases_app.py WORKSPACE [NAMESPACE ...]     the app's own tests as a program, for a system that `blood test` does not build for: each `test "..." { body }` of WORKSPACE/app becomes a function beside the
others of its file, and app/cases.blood calls the one whose number it is given (`app.cases`; "list" says them all). The bodies are not touched. WORKSPACE is changed: give a copy."""
import pathlib, re, sys
w = pathlib.Path(sys.argv[1]); only = set(sys.argv[2:]); HEAD = re.compile(r'^((?:@\w+(?:\([^)]*\))?\s*)*)test "((?:[^"\\]|\\.)*)" \{', re.M)
def end(s, i):
    """The place of the last brace of the test whose body begins at i: on its own line, or on the next one that begins with a brace, as the formatter lays them."""
    e = s.index("\n", i); after = s[e + 1:e + 2]
    if s[i:e].rstrip().endswith("}") and after not in (" ", "}"): return i + s[i:e].rindex("}")
    at = s.index("\n}", i) + 1; stop = s.find("\n", at); line = s[at:stop if stop >= 0 else len(s)]; assert not re.sub(r"^\} catch \{.*\}", "", line).strip(" }"), line; return at + line.rindex("}")
# What fails in a test has to fail here: a trap, as of an `assert`. The compiler says in which tests nothing can (WORKSPACE/calm: their numbers, by cases_app.sh).
LEAD, TAIL = " try {", "} catch { _ => { assert false } } }"; calm = set(map(int, (w / "calm").read_text().split())) if (w / "calm").exists() else set(); left = {l for l in (w / "left").read_text(encoding="utf-8").splitlines() if l and l[0] != "#"} if (w / "left").exists() else set()   # left: what only the test runner may have
def leaves(ns, body, parts):
    """Whether a test has something of `left` in it that is no number: a layer by its whole name, in the test or in what it calls of its own file."""
    want = {x if not x.startswith(ns + ".") else x[len(ns) + 1:] for x in left if not x.isdigit() and ": " not in x} ; want |= {x.split(".", 1)[1] for x in want if x.startswith("app.")}
    if not want: return False
    has = lambda t, names: any(re.search(rf"(?<![\w.]){re.escape(n)}\b", t) for n in names); mine = set(want)
    for _ in range(6): mine |= {n for n, t in parts if has(t, mine)}
    return has(body, mine)
def parts_of(t): return [(m[1], t[m.start():(t.find("\n}", m.start()) + 1 or len(t))]) for m in re.finditer(r"^(?:pub )?(?:fn|layer) ([\w.]+)", t, re.M)]
# A layer of the app's own files that stands on one of those is as they are.
for f in [f for d in ("app", "shell") for f in (w / d).rglob("*.blood")] if any(not x.isdigit() for x in left) else []:
    t = f.read_text(encoding="utf-8"); ns = re.search(r"^namespace (\S+)", t, re.M)
    for _ in range(3):
        for x in [x for x in left if ns and x.startswith(ns[1] + ".")]: left |= {f"{ns[1]}.{n}" for n, body in parts_of(t) if re.search(rf"(?<![\w.]){re.escape(x[len(ns[1]) + 1:])}\(", body)}
calls, made = [], {}
for f in sorted((w / "app").rglob("*.blood")):
    s = f.read_text(encoding="utf-8"); ns = re.search(r"^namespace (\S+)", s, re.M)
    if not ns or not HEAD.search(s) or only and ns[1] not in only: continue
    out, at = "", 0; parts = parts_of(s)
    for m in HEAD.finditer(s):
        e = end(s, m.end()); slow = '@tag("slow")' in m[1]; k = len(calls); limit = re.search(r"ms: (\d+)", m[1])
        if str(k) in left or f"{ns[1]}: {m[2]}" in left or leaves(ns[1], s[m.end():e], parts): out += s[at:m.start()] + f"pub fn left_{k}() {{}}"; at = e + 1; calls.append((None, f"{ns[1]}: {m[2]}", slow, 0)); continue
        out += s[at:m.start()] + f"pub fn {ns[1]}.case_{k}.main() {{" + (LEAD if k not in calm else "") + s[m.end():e] + (TAIL if k not in calm else "}"); at = e + 1; calls.append((f"{ns[1]}.case_{k}", m[2], slow, int(limit[1]) if limit else 0))
    made[f] = out + s[at:]
# A file of tests is none of a build's, by its name: all of them go by another.
for f in [f for d in ("app", "shell") for x in ("tests", "spec") for f in (w / d).rglob(f"*_{x}.blood")]:
    t = made.pop(f, None) or f.read_text(encoding="utf-8"); f.unlink(); f.with_name(f.stem + "_tried.blood").write_text(t, encoding="utf-8")
for f, t in made.items(): f.write_text(t, encoding="utf-8")
# And so is a folder of that name.
for d in [d for d in (w / "app").rglob("tests") if d.is_dir()]: d.rename(d.with_name("tried"))
body = "\n".join(f"        {i} => {{ {c}.main(); true }}" for i, (c, *_ ) in enumerate(calls) if c)
(w / "app/cases.blood").write_text(f"""// Made by checks/windows/cases_app.py.
namespace app.cases

/// Only a program's `main` may have what a test has (the whole machine, its own stand-ins): each test is one, and the first may call the others of its package.
pub fn main() -> u8 {{
    provide {{ std.sys.Host }} {{
        let a = std.os.args()
        let n = std.num.parse_u64(if a.len() > 0 {{ a[0].clone() }} else {{ "" }}) catch {{ _ => return 2 }}
        let there = match n {{
{body}
            _ => false
        }}
        if there {{ let _ = try std.sys.Stdio.write_out("well\\n"); 0 }} else {{ 1 }}
    }}
}}
""", encoding="utf-8")
(w / "cases.tsv").write_text("".join(f"{i}\t{c.rsplit('.', 1)[0] if c else 'left'}\t{'slow' if slow else '-'}\t{limit}\t{name}\n" for i, (c, name, slow, limit) in enumerate(calls)), encoding="utf-8"); print(len(calls), "tests")
f = w / "app/package.blood"; t = f.read_text(encoding="utf-8"); assert 'entry: "app.main"' in t; f.write_text(t.replace('    entry: "app.main"\n', ''), encoding="utf-8")   # with none named, every `main` may do what a program's first may

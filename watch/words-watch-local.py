#!/usr/bin/env python3
"""The WATCH app's word lists with only the text the watch can show. A build step with its checks.

  watch/words-watch-local.py <checkout> -o <folder> [--manifest <file>] [--keep-ready]
        writes <folder>/words/<language>.json for every list of <checkout>/i18n/words, and the manifest
  watch/words-watch-local.py <checkout> --apply [--keep-ready]
        the same into <checkout>/bindings/blood/words (manifest: bindings/blood/words-watch.json), and gives the
        target VultiWatch ALONE that folder in the place of i18n/words (project.pbxproj and project.yml).
        Every other target keeps the whole lists. A second run only writes the lists again.
  watch/words-watch-local.py <checkout> --check <VultiWatch.app | folder with words/>
        after a build: the lists that are shipped hold every entry the watch's Swift needs AS IT IS NOW, with the
        value of the whole list. Fails when the Swift got a new text after the lists were cut.
  watch/words-watch-local.py <checkout> --self-test
        shows that each check below can fail (nothing is written into the checkout)

Why: the app copies i18n/words/*.json whole into every target: 1.28 MB in a watch app that shows some 40 lines
(reports/handoff/ios/watch-2.md step 8, watch-4.md).

How the app finds a text (apple/Shared/Core/Words.swift): tr("English", values), trn(n, "English {0}", values),
shown("English") with say(text) later; the key is the English text as it stands in the code. So what the watch can
ever look up is decided by its own Swift, the files of the target VultiWatch:
  KEPT   the key of every call of tr / trn / shown / say whose key is one plain string literal;
         a raw value marked `// shown`;
         any other string literal of those files that happens to be a key of the lists (caution: five entries today);
         with --keep-ready, or when a say(...) of the app's own has a key that is not a literal: the whole ready-made
         family as well, which is every key of i18n/core.json (what the core returns as text) and every shown text.
  STOPS  (exit 3, nothing written) when a tr or trn has a key that is not one plain literal (a variable, a literal
         with \\( ) in it, two literals joined), when tr / trn / say / shown is used as a value and not called, or when
         a file other than Words.swift reaches the table itself (Words.current): this script cannot know the key then.
  STOPS  (exit 1, nothing written) when a kept key is missing from a language, is empty, is a plural where the code
         has no count or the reverse, or lacks a plural form the language needs. A missing key would show ENGLISH
         on the screen (tr falls back to the key), with no error.
  STOPS  (exit 2) when the checkout is not shaped as expected: project.yml and project.pbxproj disagree on the
         target's Swift files, a list does not read back byte for byte, Words.swift is not the one this was read from.
A call of a name that the same file declares for itself (WatchModel has a private `func say`) is not the lookup; it is
listed in the manifest under "own", and its arguments are still read for the calls inside them.

It differs from the trial, watch/words-local.py: that one kept every literal and every key of core.json and checked
nothing; this one reads the calls, says where each key is needed, stops on what it cannot resolve and on a key a
language lacks, writes en.json too by the same rule, can check a built app, and can be shown to fail.
Each list is written as the app's own tool writes it (one space of indent, the file's order), so only entries go.
Plain Python 3, nothing of a Mac in it. Nothing in <checkout>/i18n is touched.
"""
import hashlib, json, re, sys, tempfile
from pathlib import Path

NAMES = {"tr": 0, "trn": 1, "say": 0, "shown": 0}          # the lookup's name: which argument is the key
FORMS = {"ja": ["other"], "ko": ["other"], "zh-Hans": ["other"], "pl": ["one", "few", "many"]}   # else one, other (CLDR, as Words.form)
WORDS_REF = "B100D0000000000000000003"


class Stop(Exception):
    def __init__(self, code, lines): self.code, self.lines = code, lines if isinstance(lines, list) else [lines]


# ---------------------------------------------------------------- Swift, as far as a key needs it

def lex(s):
    """Tokens of Swift source: ("id", name, at) ("str", value or None, at) ("p", char, at) ("shown", "", at).
    A string with \\( ) in it has the value None, and the code inside the brackets follows it as tokens."""
    out, i, n = [], 0, len(s)

    def string(i):
        hashes = 0
        while s[i] == "#": hashes += 1; i += 1
        start = i
        quote = '"""' if s.startswith('"""', i) else '"'
        i += len(quote); close = quote + "#" * hashes; esc = "\\" + "#" * hashes
        parts, inner, plain = [], [], True
        while True:
            if i >= n: raise Stop(2, f"a string that does not end, from offset {start}")
            if s.startswith(close, i): i += len(close); break
            if s.startswith(esc, i):
                j = i + len(esc); c = s[j]
                if c == "(":
                    plain = False; depth = 1; k = j + 1; code_from = k
                    while depth:
                        if s[k] == '"' or (s[k] == "#" and re.match(r'#+"', s[k:])):
                            _, k2, more = string(k); inner += more; k = k2; continue
                        depth += s[k] == "("; depth -= s[k] == ")"; k += 1
                    inner += [(a, b, c2 + code_from) for a, b, c2 in lex(s[code_from:k - 1])]
                    i = k; continue
                if c == "u":
                    m = re.match(r"u\{([0-9a-fA-F]+)\}", s[j:]); parts.append(chr(int(m[1], 16))); i = j + m.end(); continue
                if c == "\n" and quote == '"""': i = j + 1; continue
                parts.append({"n": "\n", "t": "\t", "r": "\r", "0": "\0", '"': '"', "'": "'", "\\": "\\"}.get(c, c)); i = j + 1; continue
            if s[i] == "\n" and quote == '"': raise Stop(2, f"a string that does not end on its line, from offset {start}")
            parts.append(s[i]); i += 1
        value = "".join(parts)
        if quote == '"""' and plain:        # the lines' own indent goes, as Swift takes it off
            lines = value.split("\n"); ind = len(lines[-1]); value = "\n".join(l[ind:] for l in lines[1:-1])
        return (value if plain else None), i, inner

    while i < n:
        c = s[i]
        if c.isspace(): i += 1
        elif s.startswith("//", i):
            j = s.find("\n", i); j = n if j < 0 else j
            if re.match(r"//\s*shown\b", s[i:j]): out.append(("shown", "", i))
            i = j
        elif s.startswith("/*", i):
            depth, i = 1, i + 2
            while depth and i < n:
                if s.startswith("/*", i): depth += 1; i += 2
                elif s.startswith("*/", i): depth -= 1; i += 2
                else: i += 1
        elif c == '"' or (c == "#" and re.match(r'#+"', s[i:])):
            at = i; value, i, inner = string(i); out.append(("str", value, at)); out += inner
        elif c.isalpha() or c == "_":
            m = re.match(r"\w+", s[i:]); out.append(("id", m[0], i)); i += m.end()
        elif c == "`":
            j = s.index("`", i + 1); out.append(("id", s[i + 1:j], i)); i = j + 1
        else: out.append(("p", c, i)); i += 1
    return out


def read_swift(name, text):
    """What one file needs: (needs, stops, own, notes). needs: (key, line, how, counted)."""
    toks = lex(text)
    line = lambda at: text.count("\n", 0, at) + 1
    declares = {t[1] for a, t in zip(toks, toks[1:]) if a[:2] == ("id", "func") and t[0] == "id" and t[1] in NAMES}
    is_words = "tr" in declares
    locals_ = {t[1] for a, t in zip(toks, toks[1:]) if a[0] == "id" and a[1] in ("let", "var") and t[0] == "id" and t[1] in NAMES}
    needs, stops, own, notes = [], [], [], []
    for i, (kind, val, at) in enumerate(toks):
        prev = toks[i - 1] if i else ("p", "", 0)
        nxt = toks[i + 1] if i + 1 < len(toks) else ("p", "", 0)
        where = f"{name}:{line(at)}"
        if kind == "shown":
            last = next((t for t in reversed(toks[:i]) if t[0] == "str"), None)
            if not last or line(last[2]) != line(at) or last[1] is None: stops.append(f"{where}: `// shown` with no plain literal before it on the line")
            else: needs.append((last[1], line(at), "a raw value marked // shown", False))
            continue
        if kind == "id" and val == "Words" and nxt[:2] == ("p", ".") and not is_words:
            member = toks[i + 2][1] if i + 2 < len(toks) else ""
            after = toks[i + 4][1] if i + 4 < len(toks) and toks[i + 3][:2] == ("p", ".") else ""
            if member in ("current", "table", "englishTable") and after != "language":
                stops.append(f"{where}: reaches the table itself (Words.{member}.{after}): the key is not known here")
            continue
        if kind != "id" or val not in NAMES: continue
        if prev[:2] == ("id", "func"):
            if not is_words: notes.append(f"{where}: declares its own `func {val}`")
            continue
        if prev[:2] == ("id", "let") or prev[:2] == ("id", "var"):
            notes.append(f"{where}: declares a value named `{val}`"); continue
        if prev[:2] == ("p", "."):
            if nxt[:2] == ("p", "("): own.append(f"{where}: `.{val}(...)` is a member of something, not the lookup")
            continue
        if nxt[:2] == ("p", ":"): continue                      # an argument's label
        if nxt[:2] != ("p", "("):
            if val in locals_: notes.append(f"{where}: `{val}` here is the value this file declares"); continue
            stops.append(f"{where}: `{val}` is used as a value, not called: the key is not known here"); continue
        # a call: its arguments, split at the commas of its own level
        args, depth, j = [[]], 1, i + 2
        while depth:
            if j >= len(toks): stops.append(f"{where}: a call of `{val}` that does not close"); break
            t = toks[j]
            if t[0] == "p" and t[1] in "([{": depth += 1
            elif t[0] == "p" and t[1] in ")]}": depth -= 1
            if depth == 0: break
            if depth == 1 and t[:2] == ("p", ","): args.append([])
            else: args[-1].append(t)
            j += 1
        if is_words: continue                                   # the lookup's own body: tr calls the table with its parameter
        if val in declares:
            own.append(f"{where}: `{val}(...)` is this file's own func {val}, not the lookup"); continue
        if val in locals_:
            stops.append(f"{where}: `{val}(...)` where the file also has a value of that name"); continue
        k = NAMES[val]
        arg = args[k] if k < len(args) else []
        if len(arg) == 1 and arg[0][0] == "str" and arg[0][1] is not None:
            needs.append((arg[0][1], line(at), f"{val}(...)", val == "trn"))
        elif val == "say":
            needs.append((None, line(at), "say(...) of a text that is not a literal: the ready-made family", False))
        else:
            stops.append(f"{where}: `{val}(...)` whose key is not one plain string literal")
    lits = [(t[1], line(t[2])) for t in toks if t[0] == "str" and t[1]]
    return needs, stops, own, notes, lits, is_words


def watch_files(app):
    """The Swift files of the target VultiWatch by project.yml, checked against the project file's own list."""
    yml = (app / "apple/project.yml").read_text().splitlines()
    try: start = next(i for i, l in enumerate(yml) if l.startswith("  VultiWatch:"))
    except StopIteration: raise Stop(2, "project.yml has no target VultiWatch")
    files = []
    for l in yml[start + 1:]:
        if re.match(r"  \S", l): break
        if m := re.match(r"\s+- (?:path: )?(\S+)\s*$", l):
            p = app / "apple" / m[1]
            if p.is_dir() and p.name != "words": files += sorted(p.rglob("*.swift"))
            elif p.suffix == ".swift": files.append(p)
    pbx = (app / "apple/Vulti.xcodeproj/project.pbxproj").read_text()
    target = re.search(r"^\t\t\w{24} /\* VultiWatch \*/ = \{\n\t\t\tisa = PBXNativeTarget;.*?^\t\t\};\n", pbx, flags=re.M | re.S)
    if not target: raise Stop(2, "the project file has no target VultiWatch")
    phase = re.search(r"(\w{24}) /\* Sources \*/", target[0])
    body = re.search(rf"^\t\t{phase[1]} /\* Sources \*/ = \{{.*?^\t\t\}};\n", pbx, flags=re.M | re.S)[0]
    built = sorted(re.findall(r"/\* (\S+\.swift) in Sources \*/", body))
    mine = sorted(f.name for f in files)
    if built != mine:
        raise Stop(2, [f"project.yml and project.pbxproj give VultiWatch different Swift files:",
                       f"  only in project.yml: {sorted(set(mine) - set(built))}", f"  only in the project file: {sorted(set(built) - set(mine))}"])
    return files


def needed(app, sources=None, keep_ready=False):
    """{key: {"counted": bool, "why": [...]}} and the manifest's lists; `sources` {path: text} stands in for the files (self-test)."""
    if sources is None:
        sources = {str(f.resolve().relative_to(app)): f.read_text(encoding="utf-8") for f in watch_files(app)}
    core = json.loads((app / "i18n/core.json").read_text(encoding="utf-8"))
    all_keys = set()
    for f in sorted((app / "i18n/words").glob("*.json")): all_keys |= set(json.loads(f.read_text(encoding="utf-8")))
    keys, stops, own, notes, family, lits, words_files, shown_keys = {}, [], [], [], [], [], [], []

    def add(key, why, counted=False):
        e = keys.setdefault(key, {"counted": counted, "why": []})
        if counted and not e["counted"]: e["counted"] = True
        if why not in e["why"]: e["why"].append(why)

    for name, text in sorted(sources.items()):
        n, s, o, nt, l, is_words = read_swift(name, text)
        stops += s; own += o; notes += nt
        if is_words: words_files.append(name)
        for key, line, how, counted in n:
            if key is None: family.append(f"{name}:{line}: {how}")
            else:
                add(key, f"{name}:{line}: {how}", counted)
                if "shown" in how: shown_keys.append(key)
        lits += [(k, name, line) for k, line in l]
    if len(words_files) != 1: stops.append(f"expected one file that declares `func tr` (Words.swift), found {words_files}")
    else:
        w = sources[words_files[0]]
        for sign in ("Words.current.text(en) ?? Words.plain(en)", "func counted(_ n: Int, _ en: String)", "func ready(_ line: String)",
                     'subdirectory: "words"'):
            if sign not in w: stops.append(f"{words_files[0]} is not the lookup this script was read from: no `{sign}`")
    if stops: raise Stop(3, stops)
    direct = set(keys)
    for k, name, line in lits:                                  # caution: a literal that is a key, though no lookup has it
        if k in all_keys and k not in direct: add(k, f"{name}:{line}: a literal that is a key of the lists (no lookup seen; kept by caution)")
    if family or keep_ready:
        why = family or ["--keep-ready"]
        for k in core: add(k, "i18n/core.json: the core's ready-made text; needed by " + "; ".join(why))
    return keys, {"own": own, "notes": notes, "family": family, "ready_family_kept": bool(family or keep_ready),
                  "files": sorted(sources), "core_keys": len(core), "shown_keys": sorted(set(shown_keys))}


# ---------------------------------------------------------------- the lists

def read_lists(app):
    lists = {}
    for f in sorted((app / "i18n/words").glob("*.json")):
        text = f.read_text(encoding="utf-8"); table = json.loads(text)
        if json.dumps(table, ensure_ascii=False, indent=1) + "\n" != text:
            raise Stop(2, f"{f.name} is not written as this script writes (one space of indent): a cut list would differ in more than entries")
        lists[f.stem] = table
    if "en" not in lists or len(lists) < 2: raise Stop(2, "i18n/words has no en.json, or no other language")
    return lists


def cut(lists, keys):
    """{language: text of the cut list}; Stop(1) if a language lacks what the watch needs."""
    bad, out = [], {}
    for lang, table in lists.items():
        kept = {}
        for k, v in table.items():
            if k in keys: kept[k] = v
        for k, e in sorted(keys.items()):
            v, where = table.get(k), e["why"][0]
            if e["counted"]:
                if not isinstance(v, dict): bad.append(f"{lang}: {k!r} has no plural forms ({where})")
                else: bad += [f"{lang}: {k!r} lacks the form `{f}` ({where})" for f in FORMS.get(lang, ["one", "other"]) if not v.get(f)]
            elif lang != "en":                                  # en.json holds only the plural forms; English text is the key itself
                if all("kept by caution" in w for w in e["why"]): pass      # no lookup has it: whatever a list holds is kept as it is
                elif v is None: bad.append(f"{lang}: {k!r} is missing ({where})")
                elif all(w.startswith("i18n/core.json") for w in e["why"]): pass   # the core's: a text or a count, as core.json says
                elif not isinstance(v, str): bad.append(f"{lang}: {k!r} is a plural, and the code has no count ({where})")
                elif not v: bad.append(f"{lang}: {k!r} is empty ({where})")
        out[lang] = json.dumps(kept, ensure_ascii=False, indent=1) + "\n"
    if bad: raise Stop(1, bad)
    return out


def check_shipped(lists, keys, folder):
    """The lists in `folder` (an app, or a folder with words/) against what the Swift needs now."""
    folder = Path(folder)
    if not folder.is_dir(): raise Stop(2, f"{folder} is not there")
    w = folder / "words" if (folder / "words").is_dir() else folder
    bad = []
    for lang, table in lists.items():
        f = w / f"{lang}.json"
        if not f.is_file(): bad.append(f"{lang}: {f} is not there"); continue
        try: got = json.loads(f.read_text(encoding="utf-8"))
        except ValueError as e: bad.append(f"{lang}: {f} does not read: {e}"); continue
        for k, e in sorted(keys.items()):
            if k not in table: continue                          # en.json has no plain text; cut() has judged that
            if k not in got: bad.append(f"{lang}: {k!r} is not shipped; the watch would show it in English ({e['why'][0]})")
            elif got[k] != table[k]: bad.append(f"{lang}: {k!r} is shipped with another value than the whole list has ({e['why'][0]})")
        bad += [f"{lang}: {k!r} is shipped and is not in the whole list" for k in got if k not in table]
    if bad: raise Stop(1, bad)
    return w


def write(out_words, texts):
    out_words.mkdir(parents=True, exist_ok=True)
    for old in out_words.glob("*.json"):
        if old.stem not in texts: old.unlink()
    for lang, text in texts.items(): (out_words / f"{lang}.json").write_text(text, encoding="utf-8")


def manifest(app, lists, keys, info, texts):
    sha = lambda b: hashlib.sha256(b).hexdigest()[:16]
    return {
        "written_by": "watch/words-watch-local.py",
        "swift_files": info["files"],
        "kept_keys": len(keys),
        "ready_family_kept": info["ready_family_kept"],
        "languages": {lang: {"entries": len(json.loads(texts[lang])), "of": len(lists[lang]), "bytes": len(texts[lang].encode()),
                             "of_bytes": (app / "i18n/words" / f"{lang}.json").stat().st_size, "sha256": sha(texts[lang].encode())}
                      for lang in lists},
        "unresolved": [],                                       # with one the script stops and writes nothing
        "ready_family_needed_by": info["family"],
        "own": info["own"], "notes": info["notes"],
        "keys": {k: {"kind": "count" if e["counted"] else "text", "needed_by": e["why"]} for k, e in sorted(keys.items())},
    }


# ---------------------------------------------------------------- the project: the watch target alone

def apply_project(app):
    """VultiWatch's `words` resource is bindings/blood/words. True if something changed."""
    changed = False
    p = app / "apple/Vulti.xcodeproj/project.pbxproj"; t = p.read_text()
    target = re.search(r"^\t\t\w{24} /\* VultiWatch \*/ = \{\n\t\t\tisa = PBXNativeTarget;.*?^\t\t\};\n", t, flags=re.M | re.S)
    phase = re.search(r"(\w{24}) /\* Resources \*/", target[0])
    if not phase: raise Stop(2, "the watch target has no Resources phase")
    body = re.search(rf"^\t\t{phase[1]} /\* Resources \*/ = \{{.*?^\t\t\}};\n", t, flags=re.M | re.S)[0]
    build = re.findall(r"(\w{24}) /\* words in Resources \*/", body)
    if len(build) != 1: raise Stop(2, f"the watch's Resources has {len(build)} of `words`, not 1")
    line = re.search(rf"^\t\t{build[0]} /\* words in Resources \*/ = \{{isa = PBXBuildFile; fileRef = (\w{{24}}) /\* words \*/; \}};\n", t, flags=re.M)
    if not line: raise Stop(2, "no build file for the watch's `words`")
    if line[1] != WORDS_REF:
        old = line[1]
        entry = re.search(rf"^\t\t{old} /\* words \*/ = \{{isa = PBXFileReference;[^\n]*\n", t, flags=re.M)
        if not entry or "path = ../i18n/words;" not in entry[0]: raise Stop(2, "the watch's `words` is not i18n/words: the project is not as expected")
        if WORDS_REF in t: raise Stop(2, f"the project file has {WORDS_REF} already, and the watch does not use it")
        child = f"\t\t\t\t{old} /* words */,\n"
        if t.count(child) != 1: raise Stop(2, "`words` is not in exactly one group")
        t = t.replace(line[0], line[0].replace(old, WORDS_REF))
        t = t.replace(entry[0], entry[0] + f"\t\t{WORDS_REF} /* words */ = {{isa = PBXFileReference; lastKnownFileType = folder; name = words; path = ../bindings/blood/words; sourceTree = SOURCE_ROOT; }};\n")
        t = t.replace(child, child + f"\t\t\t\t{WORDS_REF} /* words */,\n")
        p.write_text(t); changed = True
    p = app / "apple/project.yml"; t = p.read_text()
    start = t.index("\n  VultiWatch:\n"); end = start + 1 + re.search(r"^  [#\w]", t[start + 14:], flags=re.M).start() + 13
    w = t[start:end]
    if "- path: ../bindings/blood/words\n" not in w:
        if w.count("- path: ../i18n/words\n") != 1: raise Stop(2, "project.yml: the watch target has not one `- path: ../i18n/words`")
        p.write_text(t[:start] + w.replace("- path: ../i18n/words\n", "- path: ../bindings/blood/words\n") + t[end:]); changed = True
    return changed


# ---------------------------------------------------------------- self-test

def self_test(app):
    lists = read_lists(app)
    files = {str(f.resolve().relative_to(app)): f.read_text(encoding="utf-8") for f in watch_files(app)}
    keys, _ = needed(app, files)
    texts = cut(lists, keys)
    a_text = next(k for k, e in sorted(keys.items()) if not e["counted"] and any("tr(...)" in w for w in e["why"]))
    model = next(n for n in files if n.endswith("WatchModel.swift"))
    caught = total = 0

    def expect(name, code, fn):
        nonlocal caught, total
        total += 1
        try: fn()
        except Stop as e:
            ok = e.code == code
            caught += ok
            print(f"  {'caught' if ok else 'WRONG CODE'}: {name}: exit {e.code}: {e.lines[0]}")
            return
        print(f"  NOT CAUGHT: {name}")

    def swift(extra): return lambda: needed(app, {**files, model: files[model] + extra})
    def source_without(lang, change):
        def f():
            l = {k: dict(v) for k, v in lists.items()}; change(l[lang]); cut(l, keys)
        return f
    def shipped(change):
        def f():
            with tempfile.TemporaryDirectory() as d:
                write(Path(d) / "words", texts); change(Path(d) / "words"); check_shipped(lists, keys, d)
        return f
    def drop(lang, key):
        def f(w):
            t = json.loads((w / f"{lang}.json").read_text()); del t[key]
            (w / f"{lang}.json").write_text(json.dumps(t, ensure_ascii=False, indent=1) + "\n")
        return f
    def alter(lang, key):
        def f(w):
            t = json.loads((w / f"{lang}.json").read_text()); t[key] += "!"
            (w / f"{lang}.json").write_text(json.dumps(t, ensure_ascii=False, indent=1) + "\n")
        return f

    print(f"self-test: the key used is {a_text!r}")
    expect("a tr whose key is a variable", 3, swift('\nfunc x1(_ k: String) -> String { tr(k) }\n'))
    expect("a tr whose key has a value written into it", 3, swift('\nfunc x2(_ k: String) -> String { tr("Open \\(k)") }\n'))
    expect("a tr whose key is two literals joined", 3, swift('\nfunc x3() -> String { tr("Rea" + "dy") }\n'))
    expect("a trn whose key is a variable", 3, swift('\nfunc x4(_ k: String) -> String { trn(2, k) }\n'))
    expect("tr used as a value", 3, swift('\nlet x5 = ["Ready"].map(tr)\n'))
    expect("the table reached from outside Words.swift", 3, swift('\nfunc x6(_ k: String) -> String? { Words.current.text(k) }\n'))
    expect("a tr of a text no list has", 1, lambda: cut(lists, needed(app, {**files, model: files[model] + '\nlet x7 = tr("A text that is in no list")\n'})[0]))
    expect("a trn of a text that is no plural", 1, lambda: cut(lists, needed(app, {**files, model: files[model] + f'\nlet x8 = trn(2, {json.dumps(a_text)})\n'})[0]))
    expect("a needed key gone from the Polish list", 1, source_without("pl", lambda t: t.pop(a_text)))
    expect("a needed key empty in the Japanese list", 1, source_without("ja", lambda t: t.__setitem__(a_text, "")))
    expect("a needed key a plural in the German list", 1, source_without("de", lambda t: t.__setitem__(a_text, {"one": "x", "other": "y"})))
    expect("shipped lists without one needed key (ko)", 1, shipped(drop("ko", a_text)))
    expect("shipped lists with one value changed (fr)", 1, shipped(alter("fr", a_text)))
    expect("shipped lists without a language (it)", 1, shipped(lambda w: (w / "it.json").unlink()))
    # and the other way: what must pass, passes
    total += 2
    try:
        k2, i2 = needed(app, {**files, model: files[model] + '\nfunc x9(_ t: String) -> String { t }\nlet x10 = x9("Ready")\n'}); cut(lists, k2); caught += 1
        print("  passes, as it should: a literal handed to a function that is no lookup")
    except Stop as e: print(f"  WRONGLY STOPPED: {e.lines[0]}")
    try:
        with tempfile.TemporaryDirectory() as d:
            write(Path(d) / "words", texts); check_shipped(lists, keys, d)
        caught += 1; print("  passes, as it should: the cut lists as written")
    except Stop as e: print(f"  WRONGLY STOPPED: {e.lines[0]}")
    print(f"self-test: {caught} of {total} as expected")
    return 0 if caught == total else 1


# ---------------------------------------------------------------- main

def main(argv):
    a = list(argv)
    flag = lambda f: (a.remove(f) or True) if f in a else False
    def value(f):
        if f not in a: return None
        i = a.index(f); v = a[i + 1]; del a[i:i + 2]; return v
    keep_ready, apply_, test = flag("--keep-ready"), flag("--apply"), flag("--self-test")
    out, man, check = value("-o"), value("--manifest"), value("--check")
    if len(a) != 1 or sum(map(bool, (out, apply_, test, check))) != 1: print(__doc__); return 2
    app = Path(a[0]).resolve()
    try:
        if test: return self_test(app)
        lists = read_lists(app)
        keys, info = needed(app, keep_ready=keep_ready)
        texts = cut(lists, keys)
        if check:
            w = check_shipped(lists, keys, check)
            print(f"words: {w}: every one of the {len(keys)} keys the watch's {len(info['files'])} Swift files need is shipped, in {len(lists)} lists, with the whole list's value")
            return 0
        folder = app / "bindings/blood" if apply_ else Path(out)
        if apply_ and not folder.is_dir(): raise Stop(2, f"{folder} is not there: run the drop-in first")
        m = manifest(app, lists, keys, info, texts)
        write(folder / "words", texts)
        mf = Path(man) if man else folder / "words-watch.json"
        mf.write_text(json.dumps(m, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
        check_shipped(lists, keys, folder)
        before = sum(v["of_bytes"] for v in m["languages"].values()); after = sum(v["bytes"] for v in m["languages"].values())
        for lang, v in m["languages"].items(): print(f"words: {lang}.json: {v['entries']} of {v['of']} entries, {v['bytes']} of {v['of_bytes']} bytes")
        print(f"words: {len(info['files'])} Swift files, {len(keys)} keys kept, ready-made family {'kept' if info['ready_family_kept'] else 'not needed'}; "
              f"{after} of {before} bytes; {len(info['own'])} calls that are a file's own function; manifest {mf}")
        if apply_:
            print("words: the watch target " + ("now takes bindings/blood/words" if apply_project(app) else "takes bindings/blood/words already"))
        return 0
    except Stop as e:
        what = {1: "a language lacks what the watch needs", 2: "the checkout is not as expected", 3: "a lookup this script cannot resolve"}[e.code]
        if check and e.code == 1: what = "CHECK FAILED: the lists that are shipped are not what the watch's Swift needs"
        else: what = "STOPPED, nothing written: " + what
        print(f"words: {what}:", file=sys.stderr)
        for l in e.lines: print("  " + l, file=sys.stderr)
        return e.code


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))

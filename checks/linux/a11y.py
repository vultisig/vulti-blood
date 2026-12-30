"""The toolkit's accessibility on Linux, read by libatspi (what Orca stands on) and by plain D-Bus, through the real accessibility bus and registry.
  VB_LINUX_CC and VB_LINUX_PYTHON override the compiler and Python used for test helpers.
  BLOOD_SRC=<toolkit> /usr/bin/python3.12 a11y.py            the adapter, with the address and undefined-behaviour sanitizers
  BLOOD_SRC=<toolkit> /usr/bin/python3.12 a11y.py broken     copies of it broken on purpose: each must be seen"""
import os, sys, subprocess as sp, time, threading, queue, shutil
from concurrent.futures import ThreadPoolExecutor
PYTHON = os.environ.get("VB_LINUX_PYTHON", "/usr/bin/python3.12")
CC = os.environ.get("VB_LINUX_CC", "clang-23")
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
here = os.path.dirname(os.path.abspath(__file__)); L = os.environ["BLOOD_SRC"] + "/pkg/ui/linux"
G, GRID, SCROLL, LIST, ROW, HEAD, LABEL, BUTTON, FIELD, SWITCH, DIALOG, EMBED, RADIO, IMAGE = range(14); TAB, SLIDER, SECRET = 66, 70, 72
BROKEN = [  # what is put in place of what, in a11y_linux.c
    ("a secret's value is told", "e->value = secret ? NULL : ", "e->value = "),
    ("layout boxes are told", "if (ui_ax_is_layout(&e->node)) { n = shown", "if (false) { n = shown"),
    ("words are not checked for UTF-8", "size_t valid = ui_utf8_clamp(p, raw, raw);", "size_t valid = raw;"),
    ("a new one stays at the end", "if (reordered && ok)", "if (false)"),
    ("a ring of parents is not cut", "if (u == i || ++steps > DEEP)", "if (false)"),
    ("one that went stays", "if (a->all[i].node.role != UINT8_MAX) a->all[n++]", "a->all[n++]"),
    ("focus is not told", 'if (next) tell(a, NEWS_STATE, next, "focused", 1, NULL);', ""),
    ("a disabled one can be pressed", "if (!e || (e->node.flags & UI_A11Y_FLAG_DISABLED)) return 0u;", "if (!e) return 0u;"),
    ("places without the scale", "double s = p->scale > 0.0f ? (double)p->scale : 1.0;", "double s = 1.0;"),
    ("the wrong one is pressed", "a->host.act(a->host.ctx, ask, of)", "a->host.act(a->host.ctx, ask, of + 1u)"),
    ("the window never says it is active", 'if (news) tell(a, NEWS_WINDOW', 'if (false) tell(a, NEWS_WINDOW'),
]
def build(to, change=None):
    os.makedirs(to); t = open(L + "/a11y_linux.c").read()
    if change: assert t.count(change[1]) == 1, change; t = t.replace(change[1], change[2])
    open(to + "/a11y.c", "w").write(t.replace('"../mac/', f'"{L}/../mac/').replace('"../ui_', f'"{L}/../ui_'))
    pc = sp.run(["pkg-config", "--cflags", "dbus-1"], capture_output=True, text=True).stdout.split()
    sp.run([CC, "-std=c23", "-O1", "-g", "-fsanitize=address,undefined", "-I" + L, "-I" + L + "/../mac", *pc, to + "/a11y.c", here + "/a11y_probe.c", "-o", to + "/probe", "-ldbus-1", "-lm", "-lpthread"], check=True, capture_output=True)
    return to + "/probe"

def test(probe, say):
    import dbus; from desk import Desk
    bad = []
    def ok(name, good, saw=""):
        if not good: bad.append(name)
        if say: print(("PASS " if good else "FAIL ") + name + ("" if good else f": {saw!r}"), flush=True)
    d = Desk("x11", keyring=False, size=(400, 300)); lines = queue.Queue()
    try:
        # It starts where nobody reads, and joins when somebody does.
        p = d.start(probe, stdin=sp.PIPE, stdout=sp.PIPE); threading.Thread(target=lambda: [lines.put(l.strip()) for l in p.stdout], daemon=True).start()
        def tell(*t, until=None):
            p.stdin.write("\n".join(t) + "\n"); p.stdin.flush()
            while until:
                l = lines.get(timeout=3)
                if l.startswith(until): return l
        def node(id, up, role, words="", flags=0, acts=0, level=0, pos=0, of=0, box=(10, 10, 50, 20)): return f"node {id} {up} {role} {flags} {acts} {level} {pos} {of} {' '.join(map(str, box))} {words}"
        def go(*t, focus=0): r = tell(*t, f"go {focus}", until="went"); time.sleep(0.08); return r
        ok("a first tree, with nobody reading", go(node(1, 0, G, box=(0, 0, 400, 300)), node(2, 1, HEAD, "Hello", level=1), node(3, 1, G, box=(5, 100, 300, 100)), node(4, 3, BUTTON, "One||what it does|btn-one"), node(5, 4, LABEL, "One"), node(6, 3, BUTTON, "Two", flags=8, box=(70, 10, 50, 20))) == "went 1")
        d.reader(); t = time.time(); d.wait(d.app_ref, "the app at the registry", 5); ok("joined once somebody reads, within a second", time.time() - t < 1.0, time.time() - t)
        seen = lambda: [(n["role"], n["name"]) for n in d.tree()[2:]]
        ok("layout boxes and a button's own words are left out", seen() == [("heading", "Hello"), ("push button", "One"), ("push button", "Two")], seen())
        one = d.there("One"); ok("where it is, in pixels of the screen", one["box"] == (100 + 2 * 15, 50 + 2 * 110, 100, 40), one["box"]); ok("help and id", (one["more"], one["id"]) == ("what it does", "btn-one"), one)
        two = d.there("Two"); ok("a disabled one offers nothing", two["acts"] == [] and "sensitive" not in two["states"] and "sensitive" in one["states"], two)
        A = lambda n, i: d._ax(n["ref"], "org.a11y.atspi." + i)
        ok("pressed", bool(A(one, "Action").DoAction(0)) and lines.get(timeout=2) == "act 1 4"); ok("asked for focus", bool(A(one, "Component").GrabFocus()) and lines.get(timeout=2) == "act 2 4")
        at = d._ax(d.tree()[1]["ref"], "org.a11y.atspi.Component").GetAccessibleAtPoint(140, 280, dbus.UInt32(0)); ok("found by a point", str(at[1]).endswith("/4"), at)
        # The layout box disappears from the reader's tree. In parent
        # coordinates the row is placed relative to the list, at 2x scale.
        go(node(8, 1, LIST, "Files", box=(80, 45, 200, 180)),
           node(9, 8, G, box=(5, 7, 160, 120)), node(10, 9, ROW, "Folder", box=(10, 8, 64, 32)),
           node(11, 10, BUTTON, "Open", box=(6, 3, 20, 10)))
        folder = A(d.there("Folder"), "Component")
        for coord, x, y in [(0, 290, 170), (1, 190, 120), (2, 30, 30)]:
            units = dbus.UInt32(coord)
            box = tuple(folder.GetExtents(units))
            ok(f"row geometry {coord}", box == (x, y, 128, 64) and tuple(folder.GetPosition(units)) == (x, y), box)
            ok(f"row boundaries {coord}", folder.Contains(x, y, units) and folder.Contains(x+127, y+63, units)
               and not folder.Contains(x-1, y, units) and not folder.Contains(x+128, y, units)
               and not folder.Contains(x, y+64, units))
            at = folder.GetAccessibleAtPoint(x+12, y+6, units)
            ok(f"nested button {coord}", str(at[1]).endswith("/11"), at)
        ok("window point is not a parent point", not folder.Contains(190, 120, dbus.UInt32(2)))
        go("gone 8", "gone 9", "gone 10", "gone 11")
        # Order: a new one between old ones; old ones that change places.
        go(node(2, 1, HEAD, "Hello"), node(7, 1, LABEL, "New"), node(3, 1, G), node(4, 3, BUTTON, "One"), node(6, 3, BUTTON, "Two")); ok("a new one stands where it is told", [x[1] for x in seen()] == ["Hello", "New", "One", "Two"], seen())
        go(node(6, 3, BUTTON, "Two"), node(4, 3, BUTTON, "One")); ok("two that change places", [x[1] for x in seen()] == ["Hello", "New", "Two", "One"], seen())
        go("gone 7", "gone 7", "gone 99"); ok("one that went", [x[1] for x in seen()] == ["Hello", "Two", "One"], seen())
        # What each kind says.
        go(node(20, 1, SWITCH, "Sw", flags=1), node(21, 1, SWITCH, "Mix|mixed"), node(22, 1, TAB, "Tab", flags=4), node(23, 1, SLIDER, "Sl", acts=3), node(24, 1, ROW, "Row", pos=3, of=9), node(25, 1, FIELD, "Field|h\\xc3\\xa9llo"), node(26, 1, SECRET, "Pass|hunter2"), node(27, 1, LABEL, "Code|shown-secret", flags=64), focus=25)
        w = {n["name"]: n for n in d.tree()}; ok("on, mixed, selected", "checked" in w["Sw"]["states"] and "indeterminate" in w["Mix"]["states"] and "selected" in w["Tab"]["states"], w)
        ok("more and less", w["Sl"]["acts"] == ["increment", "decrement"], w["Sl"]); at = dict(d._ax(w["Row"]["ref"]).GetAttributes()); ok("which of how many", (at.get("posinset"), at.get("setsize")) == ("3", "9"), at)
        ok("a field's text, in characters", str(A(w["Field"], "Text").GetText(1, 3)) == "él" and "focused" in w["Field"]["states"] and "editable" in w["Field"]["states"])
        ok("no secret is told", w["Pass"]["role"] == "password text" and "hunter2" not in repr(w) and "shown-secret" not in repr(w) and str(A(w["Pass"], "Text").GetText(0, -1)) == "" and str(d._ax(w["Code"]["ref"], "org.freedesktop.DBus.Properties").GetAll("org.a11y.atspi.Accessible")["Description"]) == "")
        # AT-SPI text offsets count Unicode scalars, including a CR and
        # LF separately even though the pair ends only one logical line.
        sample = "Aé🙂\nBeta γ\n\n橋\r\nEnd\u2028line\u2029P\n"
        escaped = "".join(f"\\x{b:02x}" for b in sample.encode())
        go(node(28, 1, FIELD, "Multi|" + escaped), node(29, 1, FIELD, "Hidden|" + escaped, flags=64), focus=25)
        fields = {n["name"]: n for n in d.tree()}
        def segment(name, pos, unit):
            text, start, end = A(fields[name], "Text").GetStringAtOffset(dbus.Int32(pos), dbus.UInt32(unit))
            return str(text), int(start), int(end)
        def ranges(unit, stops):
            return all(segment("Multi", i, unit) == (sample[a:b], a, b)
                       for a, b in zip(stops, stops[1:]) for i in range(a, b))
        ok("one line with CRLF, blank, LF and Unicode separators", ranges(3, [0, 4, 11, 12, 15, 19, 24, 26]))
        ok("paragraphs keep an embedded line separator", ranges(4, [0, 4, 11, 12, 15, 24, 26]))
        ok("empty last line and unterminated final line", segment("Multi", 26, 3) == ("", 26, 26)
           and segment("Field", 5, 3) == ("héllo", 0, 5))
        ok("character and protected ranges", segment("Multi", 2, 0) == ("🙂", 2, 3)
           and all(segment(name, 0, unit) == ("", 0, 0) for name in ("Pass", "Hidden") for unit in (3, 4)))
        go(node(28, 1, FIELD, "Multi|first\\x0dlast"), focus=25)
        ok("bare CR and the end of an unterminated paragraph", segment("Multi", 5, 3) == ("first\r", 0, 6)
           and segment("Multi", 10, 4) == ("last", 6, 10))
        go("gone 28", "gone 29", focus=25)
        # Trees that are wrong in themselves.
        go(node(30, 31, G, "ring a"), node(31, 32, G, "ring b"), node(32, 30, G, "ring c"), node(33, 33, G, "own parent"), node(34, 777, LABEL, "no such parent")); ok("a ring of parents hangs nobody", {"ring a", "ring b", "ring c", "own parent", "no such parent"} <= {x[1] for x in seen()} and p.poll() is None, seen())
        go(node(40, 1, LABEL, "bad \\xff\\xfe tail"), node(41, 1, LABEL, "\\xed\\xa0\\x80"), node(42, 1, LABEL, "nul\\x00after")); n = seen(); ok("bytes that are no text do not end the program", p.poll() is None and ("label", "nul") in n, n)
        go(*[node(1000 + i, 999 + i if i else 1, G, f"d{i}") for i in range(300)]); ok("300 deep", p.poll() is None and "d100" in {x[1] for x in seen()})
        go(*[f"gone {1000 + i}" for i in range(250)]); go(*[f"gone {1250 + i}" for i in range(50)]); ok("and gone again", not any(x[1].startswith("d1") for x in seen()))
        # As Orca sees it: libatspi, in a program of its own.
        q = d.start(PYTHON, "-I", here + "/a11y_reader.py", stdin=sp.PIPE, stdout=sp.PIPE); first = q.stdout.readline().strip(); ok("libatspi reads the same", first == "app Probe frame Probe heading Hello", first)
        go(node(2, 1, HEAD, "Other"), node(20, 1, SWITCH, "Sw", flags=0), focus=4); tell("active 1", until="ok"); tell("say Copied", until="said")
        time.sleep(0.5); q.stdin.write("done\n"); q.stdin.close(); heard = q.stdout.read().split("\n"); want = ["object:property-change:accessible-name 0 Other", "object:state-changed:checked 0 Sw", "object:state-changed:focused 1 One", "window:activate 0 Probe", "object:announcement 1 Copied"]
        ok("and hears what changes", all(x in heard for x in want), [x for x in want if x not in heard] + heard)
        tell("end", until="ended"); ok("it ends well", p.wait(5) == 0, p.returncode); e = open(d.T + "/err").read(); ok("nothing from the sanitizers", "Sanitizer" not in e and "runtime error" not in e, e[-1500:])
    except Exception as e: ok("ran to its end", False, repr(e))
    finally: d.close()
    return bad
if __name__ == "__main__":
    T = "/tmp/a11y-" + str(os.getpid())
    try:
        if sys.argv[1:] == ["broken"] or sys.argv[1:2] == ["one"]:
            if sys.argv[1] == "one": sys.exit("; ".join(test(sys.argv[2], False)) or 0)
            with ThreadPoolExecutor(4) as x:
                def each(i): return sp.run([sys.executable, __file__, "one", build(f"{T}/{i}", BROKEN[i])], capture_output=True, text=True)
                rs = list(x.map(each, range(len(BROKEN))))
            for b, r in zip(BROKEN, rs): print("seen  " if r.returncode else "MISSED", b[0], "->", r.stderr.strip()[:160])
            sys.exit(any(r.returncode == 0 for r in rs))
        sys.exit(1 if test(build(T + "/0"), True) else 0)
    finally: shutil.rmtree(T, ignore_errors=True)

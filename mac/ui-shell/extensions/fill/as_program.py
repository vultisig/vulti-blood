"""For lib.sh arm: the calls of fill_ext.blood as a program, app.fill_ir, for `blood build --emit ir`, which makes no library. Each call becomes a plain
function, and a main that makes each of them once provides for all what they provide for themselves in the library. Run in the workspace."""
import re

def service(layer):
    named = {"std.sys.SystemFs": "std.sys.Fs", "objc.DarwinBlockRuntime": "objc.BlockRuntime", "objc.DarwinAutoreleasePool": "objc.AutoreleasePool", "std.tasks.PoolTasks": "std.tasks.Tasks", "Live": "Mac"}
    return named.get(layer) or re.sub(r"\.Live$", "", layer)

def outside(name): return "app.fill_ext." + name if name in ("Clock", "Live", "Mac") else name

def as_plain(path, calls):
    t = open(path).read()
    t = t.replace("provide { " + system + " }", nothing).replace("provide { std.sys.Clock.Live }", nothing).replace(", key_shares.Os, key_shares.System }", " }").replace(", std.tasks.PoolTasks }", " }")
    t, n = re.subn(r"@export\(.*\)\n(pub fn .*) \{\n", lambda m: m.group(1) + " needs { " + ", ".join(needs) + " } {\n", t)
    if n != calls: raise SystemExit("lib: %s has not the %d calls there were" % (path, calls))
    open(path, "w").write(t)

system = re.search(r"provide \{ (std\.os\.Libc,.*?) \} \{", open("app/fill_ext.blood").read(), re.S).group(1)
layers = re.split(r",\s*", system) + ["std.sys.Clock.Live", "std.tasks.PoolTasks", "key_shares.Os", "key_shares.System"]
needs = [service(x) for x in layers if not x.startswith("key_shares.")] + ["key_shares.Vc"]
nothing = "provide { app.device.Fixed(0) }"
as_plain("app/fill_ext.blood", 12)
as_plain("app/fill_stock_mac.blood", 2)
open("app/fill_ir.blood", "w").write("""namespace app.fill_ir
pub fn main() -> u8 { provide { %s } { calls() } }
fn calls() -> u8 needs { %s } {
    let b: [u8; 8] = [0; 8]
    let h = app.fill_ext.vulti_fill_open(0, [], [], [], [], [], [], [], [], [])
    let n = app.fill_ext.vulti_fill_tell(h, 0, 0, []) + app.fill_ext.vulti_fill_panel(h, mut b) + app.fill_ext.vulti_fill_land(h, app.fill_ext.vulti_fill_run(app.fill_ext.vulti_fill_work(h)))
    let e = app.fill_ext.vulti_fill_end(h)
    n += app.fill_ext.vulti_fill_listed(e) + app.fill_ext.vulti_fill_part(e, 0, mut b) + app.fill_ext.vulti_fill_forget(e) + app.fill_ext.vulti_fill_close(h) + app.fill_ext.vulti_fill_language([], mut b) + app.fill_ext.vulti_fill_tint([]) + app.fill_ext.vulti_fill_stock([]) + app.fill_ext.vulti_fill_unstock([])
    if n == 0 { 1 } else { 0 }
}
""" % (", ".join(map(outside, layers)), ", ".join(map(outside, needs))))
p = "app/package.blood"; t = open(p).read(); open(p, "w").write(t.replace('entry: "app.fill_ext"', 'entry: "app.fill_ir.main"'))
# The app's own main asks for what only a program's main may have, and there is one main here.
p = "app/main.blood"; t = open(p).read(); a = t.index("pub fn main() -> u8 {"); open(p, "w").write(t[:a] + t[t.index("\n}\n", a) + 3:])

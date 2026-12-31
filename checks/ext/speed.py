#!/usr/bin/env python3
"""The extension's speed beside the released 26.9, as a person feels it: two browsers beside each other, one with each, which take turns.

  speed.py <clone of vultisig/vulti at v26.9> [EXTENSION, as `own.py make` made it; default: made here] [--browser PROGRAM | --firefox PROGRAM] [--rounds N, 40]

Both have the released driver's stand-in for the app (flows/drivers/fakeapp.mjs), which answers at once, so what differs is the extension alone: not the app, not
native messaging. Nothing of either extension is changed but native(), as the driver does it, and a clock of ours in the popup's page (the first script of it).
  popup          from the start of the popup's page to the login of the site standing there to be pressed
  popup, slept   the same, when the browser had ended the extension's worker, as it does after 30 s without use
  fill           from the press of Get to the password standing in the page's box
  page           what a page with a login costs: the time in scripts, its own among it, until 0.4 s after it was loaded (Chromium's count)
In Firefox (chrome/firefox.mjs) `popup` and `fill` alone; both get what an add-on needs there: background.scripts, an id, and leave to ask this machine by http.
Made-up sites and logins of this machine alone."""
import json, re, shutil, subprocess, sys, tempfile
from pathlib import Path
root = Path(__file__).resolve().parents[2]; a = sys.argv[1:]
def opt(n, d):
    if n in a: i = a.index(n); v = a[i + 1]; del a[i:i + 2]; return v
    return d
firefox = opt("--firefox", ""); browser, rounds = opt("--browser", "") or firefox, int(opt("--rounds", "40")); released = Path(a[0]).resolve()
head = subprocess.run(["git", "-C", released, "rev-parse", "HEAD"], capture_output=True, text=True).stdout.strip()
if not head.startswith("fd40ba83"): sys.exit(f"speed: the clone is at {head}, not at v26.9")
work = Path(tempfile.mkdtemp(prefix="vb-ext-speed-"))
try:
    own = root / "mac/ui-shell/extension/own.py"; ours = Path(a[1]).resolve() if a[1:] else work / "ours"
    if not a[1:]: subprocess.run([sys.executable, own, "make", ours], check=True, stdout=subprocess.DEVNULL)
    our_id = subprocess.run([sys.executable, own, "id"], capture_output=True, text=True, check=True).stdout.strip()
    shutil.copytree(released / "flows/sites", work / "flows/sites"); shutil.copytree(released / "flows/drivers", work / "flows/drivers")
    f = work / "flows/drivers/sites.mjs"; t = f.read_text()
    def once(x, y):
        global t
        if t.count(x) != 1: sys.exit(f"speed: sites.mjs is not as expected: {x[:70]}")
        t = t.replace(x, y)
    once('const EXT_ID = "lpoabbcehnneneflmhfkmfahdhieedgm";', 'let EXT_ID = "lpoabbcehnneneflmhfkmfahdhieedgm";')
    once("  fs.cpSync(extDir, ext, { recursive: true });", '''  fs.cpSync(globalThis.__from, ext, { recursive: true });
  const html = path.join(ext, "popup.html"), was = fs.readFileSync(html, "utf8");
  if (was.split("<head>").length !== 2) throw new Error("popup.html has no one head");
  fs.writeFileSync(html, was.replace("<head>", '<head><script src="clock.js"></script>'));
  fs.writeFileSync(path.join(ext, "clock.js"), `(() => { const seen = () => { const g = document.getElementById("get"), l = document.getElementById("get-label");
    if (!globalThis.__usable && g && !g.closest("[hidden]") && g.getClientRects().length && l && l.textContent.includes(".test")) globalThis.__usable = performance.now(); };
    new MutationObserver(seen).observe(document, { subtree: true, childList: true, attributes: true, characterData: true }); })();`);''')
    if firefox:
        shutil.copy(root / "checks/ext/chrome/firefox.mjs", work / "flows/drivers/firefox.mjs")
        once('import { FakeApp } from "./fakeapp.mjs";', 'import { FakeApp } from "./fakeapp.mjs";\nimport { firefox } from "./firefox.mjs";')
        i = t.index("  const proc = spawn(bin, ["); j = t.index("  // The harness page:")
        t = t[:i] + """  const mf = JSON.parse(fs.readFileSync(path.join(ext, "manifest.json"), "utf8")), home = path.join(dir, "home"); fs.mkdirSync(home, { recursive: true });
  delete mf.key; mf.background = { scripts: ["background.js"] }; mf.browser_specific_settings = { gecko: { id: "speed@vulti.test" } };
  mf.content_security_policy = { extension_pages: "script-src 'self'; object-src 'none'" }; fs.writeFileSync(path.join(ext, "manifest.json"), JSON.stringify(mf));
  const { cdp, base, end } = await firefox(bin, dir, ext, home, "speed@vulti.test", flag("--show"));
  const close = () => { end(); setTimeout(() => fs.rmSync(dir, { recursive: true, force: true }), 800); };
""" + t[j:]
        once("url: `chrome-extension://${EXT_ID}/harness.html`", "url: `${base}/harness.html`")
    i = t.index("const sites = selected();"); t = t[:i] + '''const FIREFOX = IS_FF, N = ROUNDS, v = SITES.find((x) => x.kind === "login" && x.layout === "classic" && x.twofa === "none" && x.scheme === "https" && !(x.extras || []).length);
const server = await start({ httpsPort: 0, httpPort: 0 }), who = [];
for (const [name, dir, id] of KINDS) {
  const app = new FakeApp(), port = await app.listen(); globalThis.__from = dir; EXT_ID = id;
  app.reset([{ host: v.host, username: ACCOUNT.username, password: ACCOUNT.password }]);
  who.push({ name, app, id, b: await launch(port), got: {} });
}
let bad = 0;
const put = (w, k, x) => { if (Number.isFinite(x)) (w.got[k] ||= []).push(x); else { bad++; console.log(`${w.name}: ${k}: NOTHING`); } };
async function open(w) {
  const p = await openPopup(w.b);
  await p.waitFor("globalThis.__usable", 3000); const at = await p.eval("globalThis.__usable"); return [p, at];
}
for (let i = 0; i < N + 2; i++) for (const w of i % 2 ? who : [...who].reverse()) {
  const b = w.b, keep = (k, x) => { if (i >= 2) put(w, k, x); };
  if (!FIREFOX) await b.site.send("Performance.enable"); await b.site.goto(`https://${v.host}:${server.ports.https}/login`); await sleep(400);
  if (!FIREFOX) keep("page", 1000 * (await b.site.send("Performance.getMetrics")).metrics.find((m) => m.name === "ScriptDuration").value);
  let [p, at] = await open(w); keep("popup", at);
  await b.site.eval(`(() => { window.__in = 0; for (const e of document.querySelectorAll("input[type=password]")) { const d = Object.getOwnPropertyDescriptor(HTMLInputElement.prototype, "value");
    e.addEventListener("input", () => { if (e.value && !window.__in) window.__in = Date.now(); }, true); } document.addEventListener("submit", (e) => { e.preventDefault(); e.stopImmediatePropagation(); }, true); })()`);
  const pressed = await p.eval(`(() => { const t = Date.now(); document.getElementById("get").click(); return t; })()`);
  let there = 0; for (let k = 0; k < 60 && !there; k++) { await sleep(50); there = await b.site.eval("window.__in").catch(() => 0); }
  keep("fill", there ? there - pressed : NaN); await p.close(); await sleep(100);
  await b.newTab(); if (FIREFOX) continue;
  await b.site.goto(`https://${v.host}:${server.ports.https}/login`); await sleep(300);
  const { targetInfos } = await b.cdp.send("Target.getTargets"), sw = targetInfos.filter((t) => t.type === "service_worker" && t.url.includes(w.id));
  for (const t of sw) await b.cdp.send("Target.closeTarget", { targetId: t.targetId });
  await sleep(300); const left = (await b.cdp.send("Target.getTargets")).targetInfos.filter((t) => t.type === "service_worker" && t.url.includes(w.id)).length;
  [p, at] = await open(w); keep("popup, slept", sw.length && !left ? at : NaN); await p.close(); await sleep(100); await b.newTab();
}
for (const k of FIREFOX ? ["popup", "fill"] : ["popup", "popup, slept", "fill", "page"]) for (const w of who) {
  const x = (w.got[k] || []).sort((a, b) => a - b); console.log(`SPEED ${k} | ${w.name} | median ${x[x.length >> 1]?.toFixed(1)} | 95 % ${x[Math.floor(x.length * 0.95)]?.toFixed(1)} | worst ${x.at(-1)?.toFixed(1)} | ${x.length} of ${N}`);
}
who.forEach((w) => { w.b.close(); w.app.close(); }); server.close(); await sleep(1000); process.exit(bad ? 1 : 0);
'''.replace("IS_FF", json.dumps(bool(firefox))).replace("ROUNDS", str(rounds)).replace("KINDS", json.dumps([["released 26.9", str(released / "extension"), "lpoabbcehnneneflmhfkmfahdhieedgm"], ["ours", str(ours), our_id]]))
    f.write_text(t)
    sys.exit(subprocess.run(["node", f, *(["--browser", browser] if browser else [])]).returncode)
finally: shutil.rmtree(work, ignore_errors=True)

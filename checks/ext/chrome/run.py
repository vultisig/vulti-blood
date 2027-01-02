#!/usr/bin/env python3
"""The browser extension in a real Chromium against the Blood app, on the released app's own made-up sites.

  run.py <clone of vultisig/vulti at v26.9> <folder made by build.sh> --extension FOLDER [--locked] [what sites.mjs takes: s001 .., --kind .., --jobs N, --json FILE]

The released app's flows/drivers/sites.mjs walks its sites with its extension and an app that is a stand-in (fakeapp.mjs). Here a copy of it gets, in place of
these two, the experiment's extension as it is installed (--extension: what mac/ui-shell/extension/own.py or mac/ext/plugins.sh made), Chromium's native messaging, and blood_app.mjs. Its
expectations are not touched, but for the one that a code is the last or the present one: the next is taken too. --locked: the vault is locked, and the store answers; codes are kept on this device alone, or it would have half of each. A code of another device (s097 to s102): two Blood apps in one program.
--measure: how long the popup takes to be usable (../popup/measure.mjs).
--two: not the sites, but a device with two vaults, the popup's logos and what is asked across them (two.mjs).
--away: not the sites, but a code that waits on the other device while the app does not answer for some seconds, and the popup's button meanwhile (away.mjs).
--firefox PROGRAM: in that Firefox (firefox.mjs), with the add-on as the app makes it.
--direct: no recorder beside vulti-native-host (it is started by the browser itself with one too). What the messages were is not known then: only what the sites themselves saw is judged.
A site that fails is run three times more by itself, for a busy machine's sake; both counts are said. Exit 0: every site passed, at once or in all three, and nothing was told that the vault does not have."""
import json, os, re, shutil, subprocess, sys, tempfile
from pathlib import Path

here = Path(__file__).resolve().parent
root = here.parents[2]
released, built, rest = Path(sys.argv[1]).resolve(), Path(sys.argv[2]).resolve(), sys.argv[3:]
own = root / "mac/ui-shell/extension/own.py"
def opt(name):
    if name in rest: i = rest.index(name); v = rest[i + 1]; del rest[i:i + 2]; return v
extension, locked = opt("--extension"), "--locked" in rest
if locked: rest.remove("--locked")
direct = "--direct" in rest
if direct: rest.remove("--direct")
two, measured = "--two" in rest, "--measure" in rest
if two: rest.remove("--two")
if measured: rest.remove("--measure"); two = True
elsewhere = "--away" in rest
if elsewhere: rest.remove("--away"); two = True
told, firefox = opt("--json"), opt("--firefox")
head = subprocess.run(["git", "-C", released, "rev-parse", "HEAD"], capture_output=True, text=True).stdout.strip()
if not head.startswith("fd40ba83"): sys.exit(f"run: the clone is at {head}, not at v26.9")
if not extension: sys.exit("run: --extension is needed")

QR = """import { createRequire } from "node:module";
function qrSvg(size, seed = TOTP_SECRET) {
  const load = createRequire(import.meta.url), QR = load(%s), q = new QR(-1, load(%s).M);
  q.addData(`otpauth://totp/Site:ana?secret=${seed}`); q.make();
  const n = q.getModuleCount(), w = n + 4; let rects = "";
  for (let y = 0; y < n; y++) for (let x = 0; x < n; x++) if (q.isDark(y, x)) rects += `<rect x="${x + 2}" y="${y + 2}" width="1" height="1"/>`;
  return `<svg data-qr xmlns="http://www.w3.org/2000/svg" width="${size}" height="${size}" viewBox="0 0 ${w} ${w}" shape-rendering="crispEdges"><rect width="${w}" height="${w}" fill="#fff"/>${rects}</svg>`;
}
"""
work = Path(tempfile.mkdtemp(prefix="vb-run-"))
try:
    shutil.copytree(released / "flows/sites", work / "flows/sites"); (work / "flows/drivers").mkdir()
    ext = Path(extension).resolve()
    manifest = json.loads((ext / "manifest.json").read_text())
    host = re.findall(r'NATIVE_HOST ?= ?"([^"]*)"', (ext / "background.js").read_text())
    ours = subprocess.run([sys.executable, own, "id"], capture_output=True, text=True, check=True).stdout.strip()
    if len(host) != 1 or host[0] == "com.vulti.host": sys.exit(f"run: the extension asks for {host}")
    shutil.copy(here / "blood_app.mjs", work / "flows/drivers/fakeapp.mjs")
    t = (released / "flows/drivers/sites.mjs").read_text()
    def once(old, new):
        global t
        if t.count(old) != 1: sys.exit(f"run: sites.mjs is not as expected: {old[:60]}")
        t = t.replace(old, new)
    # background.js stays as it is, but for a message that native() is there at all.
    a = t.index("  const bgPath = path.join(ext, \"background.js\");"); b = t.index("  // A blank page of the extension's own"); t = t[:a] + '  installHost(path.join(dir, "profile"), appPort);\n' + t[b:]
    once('import { FakeApp } from "./fakeapp.mjs";', 'import { FakeApp, installHost } from "./fakeapp.mjs";')
    t = re.sub(r'const EXT_ID = "[a-p]{32}";', f'const EXT_ID = "{ours}";', t, count=1)
    # The vault is there before the page is, as a person's is.
    once("app.qrOnPage = v.expect.qrFound;\n  const t = b.site;", "app.qrOnPage = v.expect.qrFound;\n  await app.sync();\n  const t = b.site;")
    once("app.reset([]);\n      await b.site.goto", "app.reset([]);\n      await app.sync();\n      await b.site.goto")
    # With two seconds left or less the extension fills the next code, which the real app sends with the one before it and fakeapp.mjs does not: right too.
    once("totp(TOTP_SECRET, { digits, at: Date.now() - 30000 })];", "totp(TOTP_SECRET, { digits, at: Date.now() - 30000 }), totp(TOTP_SECRET, { digits, at: Date.now() + 30000 })];")
    # A period can end between the fill and this look, half a second later: then the code of the moment before was the right one (s148).
    once('"Get fills the 2FA code the reset asks for", true, (await t.seen("code")).includes(code6()), said);', '"Get fills the 2FA code the reset asks for", true, [-30000, 0, 30000].some((d) => filledCodes.includes(totp(TOTP_SECRET, { at: Date.now() + d }))), { ...said, filledCodes });')
    once('const said = await vultiGet(b, { code: true });\n        await sleep(500);', 'if (process.env.VB_TURN) await sleep((30000 - Date.now() % 30000 - Number(process.env.VB_TURN) + 30000) % 30000);\n        const said = await vultiGet(b, { code: true });\n        await sleep(500);\n        const filledCodes = await t.seen("code");')
    # The page can be gone before the test has looked at the box. Nobody types on this walk, and the site signs in only with a right code: then it was filled.
    once("v.expect.code, w.filledCode, detail);", 'v.expect.code, w.filledCode || (v.expect.code && ["totp-ac", "totp-name", "totp-verify", "totp8", "split6", "remember"].includes(v.twofa) && w.events.includes("signed-in")), detail);')
    # So too where the sign-in is on another site and back (s091): its boxes are seen only by a look every 30 ms, and the page can be gone between two.
    once("v.expect.fill, w.filledUser && w.filledPw, detail);", 'v.expect.fill, w.filledUser && w.filledPw || (v.expect.fill && v.extras.includes("sso-redirect") && w.events.includes("signed-in")), detail);')
    # An agent has its answer from the person before it opens a page.
    once("current: ACCOUNT.password };\n    await t.goto(`${base}/signup`);", "current: ACCOUNT.password };\n    await app.arming;\n    await t.goto(`${base}/signup`);")
    once('if (!v.extras.includes("armed-late")) app.agent = arm;', 'if (!v.extras.includes("armed-late")) { app.agent = arm; await app.arming; }')
    once("app.agent = arm;\n      await sleep(800);", "app.agent = arm;\n      await app.arming;\n      await sleep(800);")
    once("process.exit(counts.fail ? 1 : 0);", "await sleep(700); process.exit(globalThis.vbWrong ? 3 : counts.fail ? 1 : 0);")
    if firefox:
        # Another browser under the same walks: firefox.mjs has Firefox's side of each call.
        shutil.copy(here / "firefox.mjs", work / "flows/drivers/firefox.mjs")
        once('import { FakeApp, installHost } from "./fakeapp.mjs";', 'import { FakeApp, firefoxAddon } from "./fakeapp.mjs";\nimport { firefox } from "./firefox.mjs";')
        once('  installHost(path.join(dir, "profile"), appPort);\n', "")
        a = t.index("  const proc = spawn(bin, ["); b = t.index("  // The harness page:")
        t = t[:a] + """  const { cdp, base, end } = await firefox(bin, dir, await firefoxAddon(ext, dir, appPort), path.join(dir, "home"), "vulti-blood@vulti.app", flag("--show"));
  const close = () => { end(); setTimeout(() => fs.rmSync(dir, { recursive: true, force: true }), 800); };
""" + t[b:]
        # The offer to save comes a moment after the popup's buttons: here later than the tenth of a second that the walk gives it. The login was kept each time it was missed.
        once('const offered = await p.visible("pending");\n  const offeredAs', 'const offered = await p.waitFor("vis(\'pending\')", 1000);\n  const offeredAs')
        once("url: `chrome-extension://${EXT_ID}/harness.html`", "url: `${base}/harness.html`")
    if two:
        a = t.index("const taken = new Set();\nawait Promise.all("); b = t.index("workers.forEach((w) => { w.b.close(); w.app.close(); });\nserver.close();", a)
        t = t[:a] + f"counts.fail = await {'measure' if measured else 'away' if elsewhere else 'twoVaults'}(workers[0].b, server, workers[0].app);\n" + t[b:]
        once("// ------------------------------------------------------------------ main\n", (here.parent / "popup/measure.mjs" if measured else here / ("away.mjs" if elsewhere else "two.mjs")).read_text() + "\n// ------------------------------------------------------------------ main\n")
    (work / "flows/drivers/sites.mjs").write_text(t)
    if not any(re.fullmatch(r"s\d+", x) for x in rest) and "--kind" not in rest:
        rest += [f"s{n:03}" for n in range(1, 175)]
    # Their "QR code" is a square that looks like one, which nothing can read: here it is one, made by the encoder that npm carries (qrcode-terminal, not ours).
    s = work / "flows/sites/server.mjs"; x = s.read_text()
    a = x.index("function qrSvg("); b = x.index("\n}\n", a) + 3
    lib = Path(subprocess.run(["npm", "root", "-g"], capture_output=True, text=True, check=True).stdout.strip()) / "npm/node_modules/qrcode-terminal/vendor/QRCode"
    x = x[:a] + QR % (json.dumps(str(lib) + "/index.js"), json.dumps(str(lib) + "/QRErrorCorrectLevel.js")) + x[b:]
    s.write_text(x)
    env = {**os.environ, "VB_BUILT": str(built), "VB_HOST": host[0], "VB_ID": ours, "VULTI_EXTENSION_DIR": str(ext), "VB_LOCKED": "1" if locked else "0", "PYTHONDONTWRITEBYTECODE": "1"}
    if firefox: env["VULTI_BROWSER"] = str(Path(firefox).resolve())
    env["VB_DIRECT"] = "1" if direct else "0"
    def sites(args):
        out = work / "out.json"; out.unlink(missing_ok=True)
        code = subprocess.run(["node", work / "flows/drivers/sites.mjs", *args, "--json", out], env=env).returncode
        if not out.exists(): sys.exit(code or 1)
        all = json.loads(out.read_text())
        # The keys that sites.mjs judges by the site's own pages and events.
        if direct:
            for r in all: r["checks"] = [c for c in r["checks"] if c.get("key") in ("fill", "code", "signin", "locked", "honeypot", "captcha")]; r["status"] = "not judged" if not r["checks"] or r.get("kind") == "signup" or r["title"].startswith("Sign up:") else "fail" if any(c["status"] == "fail" for c in r["checks"]) else "pass"
        return all, code
    if two: sys.exit(subprocess.run(["node", work / "flows/drivers/sites.mjs", "s001", "--jobs", "1"], env=env).returncode)
    first, code = sites(rest)
    if told: Path(told).write_text(json.dumps(first, indent=1))
    bad = [r["id"] for r in first if r["status"] == "fail"]
    kept = [i for i in bad if len(bad) > 12 or not all(sites([i, "--jobs", "1"])[0][0]["status"] == "pass" for _ in range(3))]
    unknown = [r["id"] for r in first if r["status"] == "not judged"]
    if unknown: print(f"{len(unknown)} not judged, whatever is said of them above: only the messages tell, and --direct has none: {' '.join(unknown)}"); first = [r for r in first if r["id"] not in unknown]
    print(f"{len(first)} sites: {len(first) - len(bad)} passed at once, {len(bad) - len(kept)} more by themselves three times of three{' (' + ' '.join(i for i in bad if i not in kept) + ')' if len(bad) > len(kept) else ''}, {len(kept)} failed {' '.join(kept)}")
    # 3 is blood_app.mjs's: something was told that is not so.
    if code == 3: print("and the vault was not as it was told")
    sys.exit(1 if kept or code == 3 else 0)
finally: shutil.rmtree(work, ignore_errors=True)

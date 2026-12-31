"""A real browser on Linux and the packaged app: Chromium, with the extension that the package holds, asks through the file the app wrote for it at its start.
  /usr/bin/python3.12 browser.py INSTALLED      needs node with playwright and its Chromium; test words alone, no network"""
import json, os, subprocess as sp, sys, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from desk import Desk
I = os.path.abspath(sys.argv[1]); X = I + "/share/vulti-blood/extension"; bad = 0
def ok(name, good, saw=""):
    global bad
    bad += not good; print(("PASS " if good else "FAIL ") + name + ("" if good else f": {saw!r}"), flush=True)
HOST = [w for w in open(X + "/background.js").read().split('"') if w.startswith("com.vulti.") and w.endswith(".host")][0]
JS = r"""
const { chromium } = require('playwright');
(async () => {
  const [dir, ext, host] = process.argv.slice(2);
  const c = await chromium.launchPersistentContext(dir, { headless: false, args: ['--no-sandbox', '--disable-extensions-except=' + ext, '--load-extension=' + ext], ignoreDefaultArgs: ['--disable-extensions'] });
  const w = c.serviceWorkers()[0] || await c.waitForEvent('serviceworker', { timeout: 15000 });
  const said = await w.evaluate(h => new Promise(done => chrome.runtime.sendNativeMessage(h, { type: 'status' }, r => done({ r, e: chrome.runtime.lastError && chrome.runtime.lastError.message }))), host);
  console.log(JSON.stringify({ id: w.url().split('/')[2], ...said }));
  await c.close();
})().catch(e => { console.log(JSON.stringify({ e: String(e) })); process.exit(1); });
"""
d = Desk("x11")
try:
    C = d.T + "/config/chromium"; F = C + "/NativeMessagingHosts/" + HOST + ".json"; open(d.T + "/ask.js", "w").write(JS)
    def ask():
        r = sp.run(["unshare", "--net", "node", d.T + "/ask.js", C, X, HOST], env={**d.env, "NODE_PATH": os.environ.get("NODE_PATH", "")}, capture_output=True, text=True, timeout=60)
        try: return json.loads(r.stdout.strip().split("\n")[-1])
        except ValueError: return {"e": r.stdout[-300:] + r.stderr[-600:]}
    os.makedirs(C); r = ask(); ok("before the app ran: the browser knows no such host", not r.get("r") and "not found" in str(r.get("e")), r)
    d.reader(); a = d.app(I + "/bin/vulti-blood"); d.there("Continue", t=15); d.wait(lambda: os.path.exists(F), "the browser's file"); m = json.load(open(F))
    ok("the app wrote whom it answers", m["path"] == I + "/bin/vulti-native-host" and m["name"] == HOST and len(m["allowed_origins"]) == 1, m)
    r = ask(); ok("the extension's own id is the one that may ask", m["allowed_origins"] == [f"chrome-extension://{r.get('id')}/"], (r, m)); ok("the browser is answered by the app", (r.get("r") or {}).get("ok") is True and r["r"].get("locked") is True, r)
    m["allowed_origins"] = ["chrome-extension://" + "a" * 32 + "/"]; json.dump(m, open(F, "w")); r = ask(); ok("another extension is refused by the browser", not r.get("r") and "forbidden" in str(r.get("e")), r)
    d.close_window(); a.wait(8); a = d.app(I + "/bin/vulti-blood"); d.there("Continue", t=15); time.sleep(0.5); r = ask(); ok("the next start mends the file", (r.get("r") or {}).get("ok") is True, r); a.terminate()
except Exception as e: ok("ran to its end", False, repr(e))
finally: d.close()
sys.exit(bad > 0)

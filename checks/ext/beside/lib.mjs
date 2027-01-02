// What run.mjs stands on: a Chromium, an Edge or a Firefox with one or more unpacked extensions in one fresh profile, a site of four pages on this machine, and an app of
// the test's own (app.py) behind each extension's host. The popup is the one the toolbar opens.
import { spawn, execFileSync } from "node:child_process";
import fs from "node:fs"; import https from "node:https"; import os from "node:os"; import path from "node:path";
import { fileURLToPath } from "node:url";
const here = path.dirname(fileURLToPath(import.meta.url));
export const root = path.resolve(here, "../../.."), sleep = (ms) => new Promise((r) => setTimeout(r, ms));
export const own = (...a) => execFileSync("python3", [path.join(root, "mac/ui-shell/extension/own.py"), ...a], { encoding: "utf8" }).trim();
export const work = fs.mkdtempSync(path.join(os.tmpdir(), "vb-beside-"));
process.on("exit", () => { try { fs.rmSync(work, { recursive: true, force: true, maxRetries: 5 }); } catch {} });

const PAGES = {
  "/login": `<h1>Sign in</h1><form id=f action=/done method=get onsubmit="event.preventDefault(); window.sent = (window.sent || 0) + 1"><input id=u name=username autocomplete=username><input id=p type=password name=password autocomplete=current-password><button>Sign in</button></form>`,
  "/code": `<form id=f onsubmit="event.preventDefault(); window.sent = (window.sent || 0) + 1"><input id=c name=otp autocomplete=one-time-code maxlength=6><button>Go</button></form>`,
  "/twostep": `<form id=f onsubmit="event.preventDefault()"><input id=u name=username autocomplete=username><input id=p type=password name=password autocomplete=current-password><input id=c name=otp autocomplete=one-time-code maxlength=6></form>`,
  "/signup": `<form id=f onsubmit="event.preventDefault()"><input id=u name=email autocomplete=username><input id=p type=password autocomplete=new-password><input id=q type=password autocomplete=new-password><button>Create account</button></form>`,
  "/pay": `<form id=f onsubmit="event.preventDefault()"><input id=n autocomplete=cc-number><input id=x autocomplete=cc-exp><input id=v autocomplete=cc-csc><input id=h autocomplete=cc-name><button>Pay</button></form>`,
  "/plain": `<p>Nothing here</p>`,
};
export async function site() {
  execFileSync("openssl", ["req", "-x509", "-newkey", "rsa:2048", "-nodes", "-keyout", `${work}/k.pem`, "-out", `${work}/c.pem`, "-days", "3", "-subj", "/CN=vulti.test", "-addext", "subjectAltName=DNS:*.vulti.test"], { stdio: "ignore" });
  const s = https.createServer({ key: fs.readFileSync(`${work}/k.pem`), cert: fs.readFileSync(`${work}/c.pem`) }, (q, a) => { a.setHeader("content-type", "text/html; charset=utf-8");
    a.end(`<!doctype html><title>t</title><script>window.said = []; addEventListener("input", (e) => said.push([e.target.id, e.target.value]), true); addEventListener("error", (e) => said.push(["error", String(e.message)]));</script>${PAGES[new URL(q.url, "https://x").pathname] || PAGES["/plain"]}`); });
  await new Promise((r) => s.listen(0, "127.0.0.1", r));
  return { at: (host, p = "/login") => `https://${host}.vulti.test:${s.address().port}${p}`, end: () => { s.closeAllConnections?.(); s.close(); } };
}

/** An unpacked copy of the extension at `src`, with an empty page of its own (harness.html) and `edit`ed. */
export function copy(name, src, { firefox, gecko, edit } = {}) {
  const to = path.join(work, name); fs.rmSync(to, { recursive: true, force: true }); fs.cpSync(src, to, { recursive: true });
  fs.writeFileSync(`${to}/harness.html`, "<!doctype html><title>h</title>");
  const m = JSON.parse(fs.readFileSync(`${to}/manifest.json`, "utf8"));
  if (firefox) { delete m.key; m.background = { scripts: [m.background.service_worker || m.background.scripts[0]] }; m.browser_specific_settings = { gecko: { id: gecko, strict_min_version: "128.0" } }; }
  edit?.(m, to);
  fs.writeFileSync(`${to}/manifest.json`, JSON.stringify(m, null, 2));
  const host = /NATIVE_HOST ?= ?"([^"]*)"/.exec(fs.readFileSync(`${to}/background.js`, "utf8"))[1];
  return { dir: to, host, version: m.version };
}

/** The apps: `set(name, {...})` changes how one answers, `log(name)` is what it was asked. */
export function apps() {
  const dir = path.join(work, "apps-" + Math.random().toString(36).slice(2)); fs.mkdirSync(dir);
  const now = {};
  return { dir,
    set(name, x) { now[name] = { ...(now[name] || {}), ...x }; fs.writeFileSync(`${dir}/${name}.tmp`, JSON.stringify(now[name])); fs.renameSync(`${dir}/${name}.tmp`, `${dir}/${name}.json`); },
    log(name) { try { return fs.readFileSync(`${dir}/${name}.log`, "utf8").trim().split("\n").filter(Boolean).map((l) => JSON.parse(l)); } catch { return []; } },
    clear(name) { fs.rmSync(`${dir}/${name}.log`, { force: true }); },
    /** The word of the host `host` for a browser's folder: the program is app.py under `name`, let in is `who` alone. */
    install(name, host, who, folder, firefox) { fs.mkdirSync(folder, { recursive: true });
      const sh = `${dir}/${name}.sh`; fs.writeFileSync(sh, `#!/bin/sh\nexec python3 ${here}/app.py ${dir} ${name} "$@"\n`, { mode: 0o755 });
      fs.writeFileSync(`${folder}/${host}.json`, JSON.stringify({ name: host, description: "test", path: sh, type: "stdio", ...(firefox ? { allowed_extensions: [who] } : { allowed_origins: [`chrome-extension://${who}/`] }) })); } };
}

function connect(url) {
  return new Promise((yes, no) => { const ws = new WebSocket(url), waiting = new Map(), heard = []; let id = 0;
    ws.onmessage = (e) => { const m = JSON.parse(e.data); const w = waiting.get(m.id); if (w) { waiting.delete(m.id); m.error ? w[1](new Error(m.error.message)) : w[0](m.result); } else if (m.method) for (const h of heard) h(m); };
    ws.onerror = no; ws.onclose = () => { for (const w of waiting.values()) w[1](new Error("the browser is gone")); };
    ws.onopen = () => yes({ on: (f) => heard.push(f), close: () => ws.close(), send: (method, params = {}, sessionId) => new Promise((a, b) => { const n = ++id; waiting.set(n, [a, b]); ws.send(JSON.stringify({ id: n, method, params, sessionId }));
      setTimeout(() => { if (waiting.delete(n)) b(new Error(`${method}: no answer`)); }, 20000); }) }); });
}

/** `ext`: [{ name, id, dir }]. What the pages, the popups and the workers write to their consoles, and errors nobody caught, is in `said`. */
export async function open(bin, ext, { firefox, lang = "en-US", dir = fs.mkdtempSync(`${work}/b-`), args = [], hosts, load = true } = {}) {
  let cdp, end, base = {}, proc; const said = [];
  if (firefox) {
    const { firefox: start } = await import("../chrome/firefox.mjs"); const home = `${dir}/home`; fs.mkdirSync(home, { recursive: true }); hosts(`${home}/.mozilla/native-messaging-hosts`);
    const f = await start(bin, dir, ext[0].dir, home, ext[0].id, false); cdp = f.cdp; end = f.end; base[ext[0].name] = f.base;
    for (const x of ext.slice(1)) base[x.name] = await f.add(x.dir, x.id);
    cdp.add = f.add; cdp.script = f.script;
  } else {
    hosts(`${dir}/profile/NativeMessagingHosts`);
    proc = spawn(bin, ["--headless=new", "--remote-debugging-port=0", `--user-data-dir=${dir}/profile`, ...(load ? [`--load-extension=${ext.map((x) => x.dir).join(",")}`] : []), "--enable-unsafe-extension-debugging",
      "--host-resolver-rules=MAP *.vulti.test 127.0.0.1, MAP *.other.test 127.0.0.1", "--ignore-certificate-errors", "--no-proxy-server", "--no-first-run", `--lang=${lang}`, "--no-default-browser-check", "--disable-sync", "--password-store=basic", "--no-sandbox",
      "--disable-features=Translate,PasswordManagerOnboarding,AutofillServerCommunication", "--window-size=1100,900", ...args, "about:blank"], { stdio: "ignore", env: { ...process.env, LANGUAGE: lang.replace("-", "_") } });
    const f = `${dir}/profile/DevToolsActivePort`; for (let i = 0; i < 200 && !fs.existsSync(f); i++) await sleep(100);
    if (!fs.existsSync(f)) throw new Error(`${bin} did not start`); await sleep(50);
    const [port, p] = fs.readFileSync(f, "utf8").trim().split("\n"); cdp = await connect(`ws://127.0.0.1:${port}${p}`);
    end = () => { try { cdp.close(); } catch {} proc.kill("SIGKILL"); };
    for (const x of ext) { base[x.name] = `chrome-extension://${x.id}`;
      const there = async () => (await cdp.send("Target.getTargets")).targetInfos.some((t) => t.url.startsWith(base[x.name]));
      if (load && !(await there())) await cdp.send("Extensions.loadUnpacked", { path: x.dir }).catch(() => {});
      for (let i = 0; i < 80 && !(await there()); i++) await sleep(100); }
    cdp.on((m) => { if (m.method === "Runtime.exceptionThrown") said.push(["uncaught", m.params.exceptionDetails.exception?.description || m.params.exceptionDetails.text, m.sessionId]);
      if (m.method === "Runtime.consoleAPICalled") said.push([m.params.type, m.params.args.map((a) => a.value ?? a.description ?? "").join(" "), m.sessionId]); });
  }
  const b = { cdp, base, said, dir, proc, pid: proc?.pid, end, firefox: !!firefox };
  b.attach = async (targetId) => { const { sessionId } = await cdp.send("Target.attachToTarget", { targetId, flatten: true }), send = (m, p) => cdp.send(m, p, sessionId); await send("Runtime.enable");
    return { targetId, sessionId, send, async eval(expression) { const r = await send("Runtime.evaluate", { expression, awaitPromise: true, returnByValue: true }); if (r.exceptionDetails) throw new Error(r.exceptionDetails.exception?.description || r.exceptionDetails.text); return r.result.value; },
      async until(expr, ms = 8000) { const e = Date.now() + ms; while (Date.now() < e) { const v = await this.eval(expr).catch(() => false); if (v) return v; await sleep(25); } return false; } }; };
  b.page = async (url) => { const { targetId } = await cdp.send("Target.createTarget", { url: "about:blank" }), t = await b.attach(targetId);
    t.go = async (u) => { await t.send("Page.navigate", { url: u }); await sleep(60); if (!(await t.until(`location.href === ${JSON.stringify(u)} && document.readyState === "complete"`))) throw new Error(`${u} did not load`); await sleep(120); };
    t.close = () => cdp.send("Target.closeTarget", { targetId }).catch(() => {}); if (url) await t.go(url); return t; };
  b.harness = {}; for (const x of ext) if (load) { const { targetId } = await cdp.send("Target.createTarget", { url: `${base[x.name]}/harness.html` }); b.harness[x.name] = await b.attach(targetId); if (!(await b.harness[x.name].until("typeof chrome?.action?.openPopup === 'function'", 6000))) throw new Error(`${x.name} was not loaded`); }
  b.popups = async (name) => (await cdp.send("Target.getTargets")).targetInfos.filter((t) => t.url === `${base[name]}/popup.html`);
  /** The popup of `name` over the tab `t`. */
  b.popup = async (name, t, { ready = true } = {}) => {
    for (const x of ext) for (const p of await b.popups(x.name)) await cdp.send("Target.closeTarget", { targetId: p.targetId }).catch(() => {});
    await cdp.send("Target.activateTarget", { targetId: t.targetId }); await sleep(40);
    const at = Date.now(), how = b.harness[name].eval("chrome.action.openPopup().then(() => 'ok', (e) => String(e))").catch((e) => String(e)); let info;
    for (let i = 0; i < 400 && !info; i++) { info = (await b.popups(name))[0]; if (!info) await sleep(10); }
    if (!info) throw new Error(`the popup of ${name} did not open: ${await how}`);
    const p = await b.attach(info.targetId); p.at = at;
    p.is = (e) => p.eval(`(() => { const $ = (i) => document.getElementById(i), vis = (i) => { const e = $(i); return !!e && e.getClientRects().length > 0; }, txt = (i) => vis(i) ? $(i).textContent.trim() : ""; return (${e}); })()`);
    p.wait = async (e, ms = 8000) => { const x = Date.now() + ms; while (Date.now() < x) { const v = await p.is(e).catch(() => false); if (v) return v; await sleep(15); } return false; };
    p.press = (i) => p.is(`vis(${JSON.stringify(i)}) && !$(${JSON.stringify(i)}).disabled && ($(${JSON.stringify(i)}).click(), true)`);
    // As a person: once it is there and can be pressed, and Get once it names the site (a press in the few ms before that goes nowhere, in both).
    p.pressed = (i, ms = 5000) => p.wait(`(() => { const e = [${JSON.stringify(i)}].flat().map($).find((e) => e && e.getClientRects().length && !e.disabled && (e.id !== 'get' || e.textContent.includes('.test'))); if (e) e.click(); return !!e; })()`, ms);
    p.close = () => cdp.send("Target.closeTarget", { targetId: info.targetId }).catch(() => {});
    if (ready && !(await p.wait(READY))) throw new Error("the popup has nothing on it");
    return p; };
  return b;
}
export const READY = "vis('account-page') || vis('get') || txt('notice') || vis('pending')";

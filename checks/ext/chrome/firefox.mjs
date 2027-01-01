// A Firefox in the place of Chromium for the released sites.mjs: the few calls of Chrome's protocol that it makes, answered over Marionette, Firefox's own remote
// control, in its privileged context. The extension is a temporary add-on, as a person loads it; its popup is the one the toolbar opens.
// Other than for a person: every name is this machine; certificates of the made-up sites are taken; a popup may open without a press, and stays when it loses the
// focus; and each tab's frames are in one process (Fission off), so that a script can look into a frame of another site, as the walks do.
// What a box held is noted when it changes too: here a page can be gone before the walk's own look, every 40 ms.
import { spawn } from "node:child_process";
import fs from "node:fs";
import net from "node:net";
import path from "node:path";

const PREFS = {
  "marionette.port": 0, "network.dns.forceResolve": "127.0.0.1", "network.proxy.type": 0, "network.trr.mode": 5, "network.captive-portal-service.enabled": false, "network.connectivity-service.enabled": false,
  "extensions.openPopupWithoutUserGesture.enabled": true, "ui.popup.disable_autohide": true, "fission.autostart": false, "focusmanager.testmode": true, "intl.accept_languages": "en-US", "intl.locale.requested": "en-US",
  "signon.rememberSignons": false, "signon.autofillForms": false, "extensions.formautofill.creditCards.enabled": false, "browser.shell.checkDefaultBrowser": false, "browser.startup.homepage_override.mstone": "ignore", "browser.startup.page": 0,
  "datareporting.policy.dataSubmissionEnabled": false, "toolkit.telemetry.reportingpolicy.firstRun": false, "app.update.disabledForTesting": true, "browser.safebrowsing.malware.enabled": false, "browser.safebrowsing.phishing.enabled": false,
  "extensions.update.enabled": false, "services.settings.server": "data:,", "browser.newtabpage.enabled": false, "browser.aboutwelcome.enabled": false, "dom.disable_open_during_load": false, "security.sandbox.warn_unprivileged_namespaces": false,
};

// In every tab and popup, in its own process.
const INSIDE = `(() => {
  const pending = new Map(), watch = [];
  const frames = (w, out = []) => { out.push(w); for (let i = 0; i < w.length; i++) frames(w[i], out); return out; };
  const box = (w) => Cu.Sandbox(w, { sandboxPrototype: w, wantXrays: false, sameZoneAs: w });
  const tell = (id, error, value) => { if (pending.delete(id)) sendAsyncMessage("vb:said", { id, error, value }); };
  const run = (id, w, expression) => { const b = box(w);
    pending.set(id, w);
    Cu.exportFunction((e, v) => tell(id, e, v), b, { defineAs: "vbTell" });
    try { Cu.evalInSandbox("(async () => JSON.stringify([await (" + expression + "\\n)]))().then((v) => vbTell(null, v), (e) => vbTell(String(e && e.message || e), null))", b); } catch (e) { tell(id, String(e), null); } };
  const focused = (w) => { for (;;) { const e = w.document.activeElement; if (e && e.contentWindow) w = e.contentWindow; else return w; } };
  addEventListener("DOMWindowCreated", (e) => { const w = e.target.defaultView; if (!w) return;
    for (const [id, p] of pending) if (p === w || Cu.isDeadWrapper(p)) tell(id, "navigated", null);
    
    // A frame's first, empty window stays when its page is of the same origin.
    if (/^https?:/.test(w.location.protocol) || w !== w.top) for (const s of watch) try { Cu.evalInSandbox(s, box(w)); } catch {} }, true);
  addEventListener("unload", () => { for (const id of [...pending.keys()]) tell(id, "gone", null); });
  addMessageListener("vb:do", ({ data: m }) => { try {
    if (m.what === "eval") { const w = frames(content)[m.frame || 0]; if (!w) return sendAsyncMessage("vb:said", { id: m.id, error: "no such frame" }); return run(m.id, w, m.expression); }
    let value = null;
    if (m.what === "frames") { const site = (w) => { try { return Services.eTLD.getBaseDomainFromHost(w.location.hostname); } catch { return ""; } }, own = site(content);
      // As Chrome's tree of a tab, which has the frames of the same site alone.
      value = frames(content).flatMap((w, i) => i === 0 || site(w) === own ? [i] : []); }
    if (m.what === "watch") { watch.push(m.source); }
    if (m.what === "mouse") { const u = content.windowUtils, t = { mouseMoved: "mousemove", mousePressed: "mousedown", mouseReleased: "mouseup" }[m.type];
      if (content.synthesizeMouseEvent) content.synthesizeMouseEvent(t, m.x, m.y, { button: 0, clickCount: t === "mousemove" ? 0 : 1 }, { isDOMEventSynthesized: false, isWidgetEventSynthesized: false });
      else u.sendMouseEvent(t, m.x, m.y, 0, t === "mousemove" ? 0 : 1, 0); }
    if (m.what === "text" || m.what === "enter") { const w = focused(content), tip = Cc["@mozilla.org/text-input-processor;1"].createInstance(Ci.nsITextInputProcessor);
      if (!tip.beginInputTransactionForTests(w)) throw new Error("no input");
      if (m.what === "text") tip.commitCompositionWith(m.text);
      else { const k = new w.KeyboardEvent("", { key: "Enter", code: "Enter", keyCode: 13 }); tip.keydown(k); tip.keyup(k); } }
    sendAsyncMessage("vb:said", { id: m.id, value: JSON.stringify([value]) });
  } catch (e) { sendAsyncMessage("vb:said", { id: m.id, error: String(e) }); } });
})();`;

// In the browser's window.
const OUTSIDE = `
  const ids = new WeakMap(); let next = 0, asked = 0; const waiting = new Map(), watched = [];
  // A popup is loaded out of sight and moved to its panel: another element with the same page in it.
  const popups = () => [...document.querySelectorAll(".webextension-popup-browser")].filter((b) => b.isConnected && b.browsingContext && b.closest("panel")?.state === "open");
  const all = () => [...gBrowser.browsers, ...popups()];
  const id = (b) => { if (b.classList.contains("webextension-popup-browser")) return "p" + b.browsingContext.browserId; if (!ids.has(b)) ids.set(b, "t" + ++next); return ids.get(b); };
  const of = (t) => { const b = all().find((x) => id(x) === t); if (!b) throw new Error("no such target"); return b; };
  Services.mm.addMessageListener("vb:said", ({ data: m }) => { const w = waiting.get(m.id); if (w) { waiting.delete(m.id); m.error ? w.no(new Error(m.error)) : w.yes(m.value); } });
  Services.mm.loadFrameScript("data:application/javascript;charset=utf-8," + encodeURIComponent(arguments[0]), true);
  const tell = (b, m) => new Promise((yes, no) => { const id = ++asked; waiting.set(id, { yes, no, b }); b.messageManager.sendAsyncMessage("vb:do", { ...m, id });
    setTimeout(() => { if (waiting.delete(id)) no(new Error("no answer")); }, m.what === "eval" ? 15000 : 4000); });
  gBrowser.tabContainer.addEventListener("TabRemotenessChange", (e) => { const b = e.target.linkedBrowser; for (const [k, w] of waiting) if (w.b === b) { waiting.delete(k); w.no(new Error("navigated")); }
    for (const [x, source] of watched) if (x === b) tell(b, { what: "watch", source }).catch(() => {}); });
  const system = Services.scriptSecurityManager.getSystemPrincipal();
  const calls = {
    list: () => all().map((b) => ({ targetId: id(b), url: b.currentURI.spec, type: "page" })),
    open: ({ url }) => { const t = gBrowser.addTab(url, { triggeringPrincipal: system }); gBrowser.selectedTab = t; return id(t.linkedBrowser); },
    close: ({ target }) => { const b = of(target); if (popups().includes(b)) b.closest("panel").hidePopup(); else gBrowser.removeTab(gBrowser.getTabForBrowser(b), { skipPermitUnload: true, animate: false }); },
    front: ({ target }) => { gBrowser.selectedTab = gBrowser.getTabForBrowser(of(target)); },
    go: ({ target, url }) => { of(target).fixupAndLoadURIString(url, { triggeringPrincipal: system }); },
    cookies: () => { Services.cookies.removeAll(); },
    watch: ({ target, source }) => { const b = of(target); watched.push([b, source]); return tell(b, { what: "watch", source }); },
    inside: ({ target, m }) => tell(of(target), m),
    base: ({ id }) => WebExtensionPolicy.getByID(id).getURL("").replace(/\\/$/, ""),
  };
  window.vb = async (call, args) => JSON.stringify([await calls[call](args || {})]);
`;

class Marionette {
  constructor(port) { this.n = 0; this.waiting = new Map(); this.b = Buffer.alloc(0); this.s = net.connect(port, "127.0.0.1"); this.hello = new Promise((r, no) => { this.greeted = r; this.s.on("error", no); });
    this.s.on("data", (d) => { this.b = Buffer.concat([this.b, d]);
      for (;;) { const c = this.b.indexOf(58); if (c < 0) return; const n = Number(this.b.subarray(0, c)); if (this.b.length < c + 1 + n) return;
        const m = JSON.parse(this.b.subarray(c + 1, c + 1 + n)); this.b = this.b.subarray(c + 1 + n);
        if (!Array.isArray(m)) { this.greeted(m); continue; }
        const w = this.waiting.get(m[1]); this.waiting.delete(m[1]); if (w) m[2] ? w.no(new Error(`${m[2].error}: ${m[2].message}`)) : w.yes(m[3]); } });
    this.s.on("close", () => { for (const w of this.waiting.values()) w.no(new Error("Firefox is gone")); }); }
  send(name, params = {}) { const id = ++this.n, t = JSON.stringify([0, id, name, params]); return new Promise((yes, no) => { this.waiting.set(id, { yes, no }); this.s.write(`${Buffer.byteLength(t)}:${t}`); }); }
}

/** `add`: the folder of the add-on, `home`: with the word of the native host in it. `on`: the add-on's id. */
export async function firefox(bin, dir, add, home, on, show) {
  const profile = path.join(dir, "profile"), file = path.join(profile, "MarionetteActivePort");
  fs.mkdirSync(profile, { recursive: true });
  fs.writeFileSync(path.join(profile, "user.js"), Object.entries(PREFS).map(([k, v]) => `user_pref(${JSON.stringify(k)}, ${JSON.stringify(v)});\n`).join(""));
  const env = { ...process.env, HOME: home, MOZ_CRASHREPORTER_DISABLE: "1", MOZ_REMOTE_ALLOW_SYSTEM_ACCESS: "1", MOZ_DISABLE_AUTO_SAFE_MODE: "1", TMPDIR: dir }; for (const k of ["XDG_CONFIG_HOME", "DBUS_SESSION_BUS_ADDRESS"]) delete env[k];
  const proc = spawn(bin, ["--marionette", "--no-remote", ...(show ? [] : ["--headless"]), "--width", "1100", "--height", "900", "--profile", profile], { env, stdio: process.env.VB_LOG ? "inherit" : "ignore" });
  for (let i = 0; i < 300 && !fs.existsSync(file); i++) await new Promise((r) => setTimeout(r, 100));
  if (!fs.existsSync(file)) { proc.kill(); throw new Error(`${bin} did not start`); }
  const m = new Marionette(Number(fs.readFileSync(file, "utf8"))); await m.hello;
  await m.send("WebDriver:NewSession", { acceptInsecureCerts: true });
  await m.send("Marionette:SetContext", { value: "chrome" });
  await m.send("Addon:Install", { path: add, temporary: true });
  await m.send("WebDriver:ExecuteScript", { script: OUTSIDE, args: [INSIDE], sandbox: null });
  const call = async (name, args) => { const r = await m.send("WebDriver:ExecuteAsyncScript", { script: "const done = arguments[arguments.length - 1]; window.vb(arguments[0], arguments[1]).then((v) => done({ v }), (e) => done({ e: String(e && e.message || e) }));", args: [name, args || {}], scriptTimeout: 20000, sandbox: null });
    const x = r.value; if (x.e) throw new Error(x.e); return JSON.parse(x.v)[0] ?? undefined; };
  const inside = async (target, what) => { const v = await call("inside", { target, m: what }); return v === undefined ? undefined : JSON.parse(v)[0] ?? undefined; };
  const on_ = {
    "Target.getTargets": async () => ({ targetInfos: await call("list") }),
    "Target.createTarget": async (p) => ({ targetId: await call("open", p) }),
    "Target.closeTarget": (p) => call("close", { target: p.targetId }), "Target.activateTarget": (p) => call("front", { target: p.targetId }),
    "Target.attachToTarget": async (p) => ({ sessionId: p.targetId }),
    "Runtime.enable": async () => ({}), "Page.enable": async () => ({}), "Network.enable": async () => ({}),
    "Network.clearBrowserCookies": () => call("cookies"),
    "Page.navigate": (p, t) => call("go", { target: t, url: p.url }),
    "Page.addScriptToEvaluateOnNewDocument": (p, t) => call("watch", { target: t, source: p.source.replace('addEventListener("pagehide", note);', 'for (const e of ["pagehide", "input", "change", "submit"]) addEventListener(e, note, true);') }),
    // A flat tree: who reads it walks all of it.
    "Page.getFrameTree": async (p, t) => { const all = await inside(t, { what: "frames" }), one = (i) => ({ frame: { id: String(i) } }); return { frameTree: { ...one(0), childFrames: all.slice(1).map(one) } }; },
    "Page.createIsolatedWorld": async (p) => ({ executionContextId: Number(p.frameId) + 1 }),
    "Runtime.evaluate": async (p, t) => { try { return { result: { value: await inside(t, { what: "eval", frame: (p.contextId || 1) - 1, expression: p.expression }) } }; } catch (e) { return { exceptionDetails: { text: e.message } }; } },
    "Input.dispatchMouseEvent": (p, t) => inside(t, { what: "mouse", type: p.type, x: p.x, y: p.y }),
    "Input.insertText": async (p, t) => { await new Promise((r) => setTimeout(r, Number(process.env.VB_THINK || 0))); return inside(t, { what: "text", text: p.text }); },
    "Input.dispatchKeyEvent": async (p, t) => { if (p.type === "rawKeyDown") await inside(t, { what: "enter" }); },
  };
  const cdp = { send: async (name, p = {}, t) => { if (!on_[name]) throw new Error(`${name}: not in firefox.mjs`); return (await on_[name](p, t)) ?? {}; }, close: () => m.s.destroy() };
  // Another add-on beside it, or a newer copy of one that is there: its address.
  const more = async (folder, id) => { await m.send("Addon:Install", { path: folder, temporary: true }); return call("base", { id }); };
  const script = async (text, ...args) => (await m.send("WebDriver:ExecuteAsyncScript", { script: `const done = arguments[arguments.length - 1]; (async (...args) => { ${text} })(...[...arguments].slice(0, -1)).then((v) => done({ v }), (e) => done({ e: String(e) }));`, args, sandbox: null })).value;
  return { cdp, base: await call("base", { id: on }), add: more, script, end: () => { try { m.s.destroy(); } catch {} try { proc.kill(); } catch {} } };
}

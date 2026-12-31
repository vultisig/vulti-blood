// keys.mjs BROWSER PROGRAM EXTENSION      whether the browser gives the extension the key that its manifest suggests and that the app's texts name (blood/ui_app/core/os.blood).
// BROWSER: chromium (Chrome, Edge, Brave too) or firefox; PROGRAM: its executable; EXTENSION: the folder that this browser takes. A browser that keeps a key for itself
// says nothing at the load: chrome.commands.getAll then has "" for it. Firefox says every key that was asked for, so there the key is pressed, and has to arrive.
// Nothing but node: it runs on a Windows of GitHub's as well. Exit 1: another key, or none. The browser runs unseen, in a new profile.
import { spawn } from "node:child_process"; import fs from "node:fs"; import net from "node:net"; import os from "node:os"; import path from "node:path"; import { fileURLToPath } from "node:url";
const [kind, program, folder] = process.argv.slice(2), ext = path.resolve(folder), manifest = JSON.parse(fs.readFileSync(path.join(ext, "manifest.json"), "utf8"));
const here = process.platform === "win32" ? "windows" : process.platform === "darwin" ? "mac" : "linux", sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const wants = manifest.commands.fill.suggested_key, want = wants[here] ?? wants.default, profile = fs.mkdtempSync(path.join(os.tmpdir(), "keys-"));
let child, bad = 0; const ok = (what, good, more = "") => { console.log(`${good ? "ok  " : "FAIL"} ${what}${more && ": " + more}`); if (!good) bad = 1; };
for (const e of ["uncaughtException", "unhandledRejection"]) process.on(e, (x) => { console.log(`FAIL ${x?.message ?? x}`); child?.kill(); process.exit(1); });
const late = setTimeout(() => { console.log("FAIL no answer in 60 s"); child?.kill(); process.exit(1); }, 60000);
// What the app says to press where it is no Apple's: one text of os.blood.
const said = fs.readFileSync(path.join(path.dirname(fileURLToPath(import.meta.url)), "../../blood/ui_app/core/os.blood"), "utf8");
const named = said.match(/replace\("⌘⇧L", "([^"]+)"\)/)?.[1]; for (const k of ["linux", "windows"]) ok(`the app's texts name the manifest's key on ${k}`, named === (wants[k] ?? wants.default), `${named}, ${wants[k] ?? wants.default}`);
ok("on a Mac too", wants.mac === "Command+Shift+L" && said.includes("⌘⇧L"));
if (kind === "firefox") {
  child = spawn(program, ["-marionette", "-headless", "-no-remote", "-profile", profile], { stdio: "ignore", env: { ...process.env, MOZ_REMOTE_ALLOW_SYSTEM_ACCESS: "1" } });
  fs.writeFileSync(path.join(profile, "user.js"), 'user_pref("marionette.port", 0);\nuser_pref("browser.aboutwelcome.enabled", false);\nuser_pref("datareporting.policy.dataSubmissionEnabled", false);\nuser_pref("app.update.disabledForTesting", true);\n');
  const at = path.join(profile, "MarionetteActivePort"); while (!fs.existsSync(at) || !fs.readFileSync(at, "utf8").trim()) await sleep(200);
  const s = net.connect(Number(fs.readFileSync(at, "utf8")), "127.0.0.1"); let buf = Buffer.alloc(0), n = 0; const waits = new Map();
  s.on("data", (d) => { buf = Buffer.concat([buf, d]); for (;;) { const i = buf.indexOf(58), size = Number(buf.subarray(0, i)); if (i < 0 || buf.length < i + 1 + size) return;
    const m = JSON.parse(buf.subarray(i + 1, i + 1 + size)); buf = buf.subarray(i + 1 + size); if (Array.isArray(m)) { const w = waits.get(m[1]); waits.delete(m[1]); m[2] ? w[1](new Error(m[2].message)) : w[0](m[3]); } } });
  s.on("error", () => {});   // it goes with the browser, at the end
  const call = (name, params = {}) => new Promise((y, no) => { const t = JSON.stringify([0, ++n, name, params]); waits.set(n, [y, no]); s.write(`${Buffer.byteLength(t)}:${t}`); });
  await call("WebDriver:NewSession", {}); await call("Addon:Install", { path: ext, temporary: true }); await call("Marionette:SetContext", { value: "chrome" });
  const r = (await call("WebDriver:ExecuteAsyncScript", { scriptTimeout: 20000, args: [manifest.browser_specific_settings.gecko.id, want], script: `const [id, want, done] = arguments; (async () => {
    const e = WebExtensionPolicy.getByID(id).extension, all = await e.shortcuts.allCommands(), parts = want.split("+"), k = parts.pop(); let came = 0; e.shortcuts.onCommand = () => { came++; };
    // The browser's own keys with the same letter and the same others held down.
    const mods = parts.map((p) => ({ Ctrl: "control", Command: "meta", Alt: "alt", Shift: "shift" })[p]).sort().join(), accel = Services.appinfo.OS === "Darwin" ? "meta" : "control";
    const own = [...document.querySelectorAll("key")].filter((x) => !x.closest('[id^="ext-keyset"]') && (x.getAttribute("key") || "").toUpperCase() === k && (x.getAttribute("modifiers") || "").replace("accel", accel).split(/[ ,]+/).filter(Boolean).sort().join() === mods).map((x) => x.id || x.getAttribute("command"));
    const tip = Cc["@mozilla.org/text-input-processor;1"].createInstance(Ci.nsITextInputProcessor); tip.beginInputTransactionForTests(window, () => true); const held = parts.map((p) => new KeyboardEvent("", { key: { Ctrl: "Control", Command: "Meta" }[p] || p }));
    for (const h of held) tip.keydown(h); const press = new KeyboardEvent("", { key: k, code: "Key" + k, keyCode: k.charCodeAt(0) }); tip.keydown(press); tip.keyup(press); for (const h of held) tip.keyup(h);
    await new Promise((r) => setTimeout(r, 1000)); return { version: Services.appinfo.version, shortcut: all.find((c) => c.name === "fill")?.shortcut, own, came };
  })().then(done, (e) => done({ error: String(e) }));` })).value;
  console.log(`Firefox ${r.version}, ${here}`); if (r.error) console.log(r.error); ok("it has the key", r.shortcut === want, r.shortcut); ok("no key of the browser's own is the same", r.own?.length === 0, String(r.own)); ok("a press of it comes to the extension, once", r.came === 1, String(r.came));
} else {
  child = spawn(program, ["--headless=new", "--remote-debugging-pipe", "--enable-unsafe-extension-debugging", "--no-first-run", ...(here === "linux" ? ["--no-sandbox"] : []), `--user-data-dir=${profile}`, "about:blank"], { stdio: ["ignore", "ignore", "ignore", "pipe", "pipe"] });
  const waits = new Map(); let n = 0, rest = "";
  child.stdio[4].on("data", (d) => { rest += d; for (let i; (i = rest.indexOf("\0")) >= 0; rest = rest.slice(i + 1)) { const m = JSON.parse(rest.slice(0, i)), w = waits.get(m.id); if (w) { waits.delete(m.id); m.error ? w[1](new Error(m.error.message)) : w[0](m.result); } } });
  const call = (method, params = {}, sessionId) => new Promise((y, no) => { waits.set(++n, [y, no]); child.stdio[3].write(JSON.stringify({ id: n, method, params, sessionId }) + "\0"); });
  const { id } = await call("Extensions.loadUnpacked", { path: ext }); let t; while (!t) { t = (await call("Target.getTargets")).targetInfos.find((x) => x.type === "service_worker" && x.url.startsWith(`chrome-extension://${id}/`)); if (!t) await sleep(200); }
  const { sessionId } = await call("Target.attachToTarget", { targetId: t.targetId, flatten: true });
  // A worker that has only begun has no `chrome.commands` yet.
  let all; while (!Array.isArray(all)) { all = (await call("Runtime.evaluate", { expression: "globalThis.chrome?.commands?.getAll()", awaitPromise: true, returnByValue: true }, sessionId)).result.value; if (!Array.isArray(all)) await sleep(200); }
  console.log(`${(await call("Browser.getVersion")).product}, ${here}`); const has = all.find((c) => c.name === "fill")?.shortcut;
  ok("the browser gives it the key", has === want, `"${has}" for "${want}"`);
}
clearTimeout(late); child.kill(); await sleep(500); try { fs.rmSync(profile, { recursive: true, force: true, maxRetries: 5 }); } catch {} process.exit(bad);

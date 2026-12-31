// fill.mjs CHROMIUM PROFILE EXTENSION x11|wayland ID     fill.py's hands in a real browser: a line of JSON in, [what, ...], a line of JSON out. The page is typed in and
// clicked by the browser's own input, as a person's; the popup is the one that the toolbar opens. It speaks the browser's protocol itself: Playwright shows no popup.
import { spawn } from "node:child_process"; import { createInterface } from "node:readline"; import fs from "node:fs";
const [bin, profile, ext, wayland, id] = process.argv.slice(2), sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const b = spawn(bin, ["--no-sandbox", "--no-first-run", "--no-default-browser-check", "--remote-debugging-port=0", `--user-data-dir=${profile}`, `--disable-extensions-except=${ext}`, `--load-extension=${ext}`,
  "--disable-features=DisableLoadExtensionCommandLineSwitch", "--no-proxy-server", "--ignore-certificate-errors", "--host-resolver-rules=MAP * 127.0.0.1", "--disable-gpu", "--password-store=basic", "--window-size=660,700", "--window-position=1330,60",
  ...(wayland === "wayland" ? ["--ozone-platform=wayland"] : []), "about:blank"], { stdio: "ignore", env: { ...process.env, DBUS_SESSION_BUS_ADDRESS: "disabled:", NO_AT_BRIDGE: "1" } });   // off the desktop's bus: a reader of the screen has the app alone
process.on("exit", () => b.kill());
let port; for (let i = 0; i < 200 && !port; i++) { await sleep(100); try { port = fs.readFileSync(profile + "/DevToolsActivePort", "utf8").split("\n"); } catch {} }
const ws = new WebSocket(`ws://127.0.0.1:${port[0]}${port[1]}`); await new Promise((r) => (ws.onopen = r));
let n = 0; const asked = new Map(); ws.onmessage = (e) => { const m = JSON.parse(e.data); if (asked.has(m.id)) { const [yes, no] = asked.get(m.id); asked.delete(m.id); m.error ? no(new Error(m.error.message)) : yes(m.result); } };
const send = (method, params = {}, sessionId) => new Promise((yes, no) => { asked.set(++n, [yes, no]); ws.send(JSON.stringify({ id: n, method, params, sessionId })); });
const targets = async () => (await send("Target.getTargets")).targetInfos;
const find = async (f, t = 10000) => { for (const end = Date.now() + t; Date.now() < end; await sleep(100)) { const x = (await targets()).find(f); if (x) return x; } throw new Error("no such page: " + (await targets()).map((x) => x.type + " " + x.url).join(", ")); };
const attach = async (x) => (await send("Target.attachToTarget", { targetId: x.targetId, flatten: true })).sessionId;
const run = async (s, expression) => { const r = await send("Runtime.evaluate", { expression, awaitPromise: true, returnByValue: true, userGesture: true }, s); if (r.exceptionDetails) throw new Error(r.exceptionDetails.exception?.description || r.exceptionDetails.text); return r.result.value; };
const site = await find((x) => x.type === "page" && x.url === "about:blank"), page = await attach(site); await find((x) => x.url === `chrome-extension://${id}/background.js`);
await send("Target.createTarget", { url: `chrome-extension://${id}/_locales/en/messages.json`, background: true }); const own = await attach(await find((x) => x.type === "page" && x.url.includes("messages.json")));
let popup = null, P = null;
const middle = async (s, sel) => { const p = await run(s, `(() => { const e = document.querySelector(${JSON.stringify(sel)}); if (!e) return null; e.scrollIntoView({ block: "center" }); const r = e.getBoundingClientRect(); return r.width ? [r.x + r.width / 2, r.y + r.height / 2] : null; })()`); if (!p) throw new Error("not in sight: " + sel); return p; };
const click = async (s, sel) => { const [x, y] = await middle(s, sel); for (const type of ["mouseMoved", "mousePressed", "mouseReleased"]) await send("Input.dispatchMouseEvent", { type, x, y, button: type === "mouseMoved" ? "none" : "left", clickCount: 1 }, s); };
const put = async (s, sel, text) => { await click(s, sel); await run(s, `document.querySelector(${JSON.stringify(sel)}).select?.()`); await send("Input.insertText", { text }, s); };
const hands = {
  go: async (url) => { await send("Page.navigate", { url }, page); for (let i = 0; i < 80; i++) { await sleep(100); if (await run(page, `location.href.startsWith(${JSON.stringify(url)}) && document.readyState === "complete"`).catch(() => false)) break; } await sleep(300); return run(page, "location.href"); },
  page: (js) => run(page, js), click: (sel) => click(page, sel), type: (sel, text) => put(page, sel, text),
  open: async () => { await send("Target.activateTarget", { targetId: site.targetId }); const said = await run(own, 'chrome.action.openPopup().then(() => "ok", String)').catch(String); try { popup = await find((x) => x.url === `chrome-extension://${id}/popup.html`, 5000); } catch (e) { throw new Error(said + "; " + e.message); } P = await attach(popup); await sleep(700); return hands.said(); },
  shown: async () => { popup = await find((x) => x.url.endsWith("/popup.html"), 6000); P = await attach(popup); await sleep(700); return hands.said(); },
  said: () => run(P, `document.body.innerText + " " + [...document.querySelectorAll("input")].filter((e) => e.getClientRects().length && e.type !== "password" && e.type !== "checkbox").map((e) => e.value).join(" ")`),
  press: (sel) => click(P, sel), put: (sel, text) => put(P, sel, text), pop: (js) => run(P, js),
  own: (js) => run(own, js), shut: async () => { await send("Target.closeTarget", { targetId: popup.targetId }).catch(() => {}); return true; }, id: () => id };
console.log(JSON.stringify({ ok: id }));
for await (const line of createInterface({ input: process.stdin })) { const [what, ...a] = JSON.parse(line); try { console.log(JSON.stringify({ ok: (await hands[what](...a)) ?? null })); } catch (e) { console.log(JSON.stringify({ no: String(e.message || e).slice(0, 400) })); } }
process.exit(0);

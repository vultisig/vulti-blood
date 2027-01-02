// The extension's worker against the one list of its messages (blood/ui_app/tests/d_messages_tests.blood, whose test holds the app to the same lines).
//
//   node run.mjs [EXTENSION]        the extension: blood/ext/browser, or a folder that own.py or release/extensions.py made
//   node run.mjs --broken           a copy of the worker with one fault for each kind of message: each has to be noticed
//
// background.js runs as it is in a VM with a stand-in browser. Its app is the list: a message is answered by the line that has it, word for word; one that no line has is a
// fault, and so is a line that nothing here sends. What the replies lead to is looked at too: each of their fields has to be read by background.js or popup.js, and to matter.
// No browser and no app needed; the clock is the test's own.
import fs from "node:fs";
import path from "node:path";
import vm from "node:vm";
import { fileURLToPath } from "node:url";
const root = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "../../..");
const folder = process.argv[2] && !process.argv[2].startsWith("--") ? path.resolve(process.argv[2]) : path.join(root, "blood/ext/browser");
const source = fs.readFileSync(path.join(folder, "background.js"), "utf8"), popup = fs.readFileSync(path.join(folder, "popup.js"), "utf8");
const list = [...fs.readFileSync(path.join(root, "blood/ui_app/tests/d_messages_tests.blood"), "utf8").matchAll(/^    \(r#"(.*?)"#, r#"(.*?)"#, ".*"\)$/gm)].map(([, m, r]) => ({ m: JSON.parse(m), r: JSON.parse(r) }));
if (list.length < 30) throw new Error(`only ${list.length} lines read`);
// The same whatever the order of the names is.
const plain = (x) => (Array.isArray(x) ? x.map(plain) : x && typeof x === "object" ? Object.fromEntries(Object.keys(x).sort().map((k) => [k, plain(x[k])])) : x), same = (x) => JSON.stringify(plain(x));

// What a helper starts the app for (native_host.blood, starts_app; safari.blood). Nobody pressed anything for what a page or the open popup asks by itself: none of those may.
const mayStart = (m) => !String(m.type).startsWith("agent-") && m.type !== "code-ask-status" && !(m.type === "status" && "wait" in m);
const POPUP = "chrome-extension://vulti/popup.html";
function world(code, lines, url, page = {}) {
  let now = 1766700000000, timers = [], n = 0, onMessage;
  const w = { sent: [], done: [], none: [], starts: [] }, session = new Map(), copy = (x) => (x === undefined ? x : JSON.parse(JSON.stringify(x)));
  const tab = { id: 7, windowId: 1, url, active: true, status: "complete" };
  w.tab = tab;
  class At extends Date { constructor(...a) { super(...(a.length ? a : [now])); } static now() { return now; } }
  const event = { addListener() {} };
  const chrome = {
    runtime: { lastError: undefined, getURL: (p) => "chrome-extension://vulti/" + p, onMessage: { addListener: (f) => { onMessage = f; } }, onInstalled: event, onStartup: event,
      sendNativeMessage(host, m, reply) {
        w.sent.push(copy(m));
        if (w.alone && mayStart(m)) w.starts.push(copy(m));
        const line = lines.find((l) => same(l.m) === same(m));
        if (!line) w.none.push(copy(m));
        queueMicrotask(() => reply(line ? copy(line.r) : { ok: false, error: "not in the list" }));
      } },
    tabs: { query: async () => [{ ...tab }], get: async () => ({ ...tab }), sendMessage: async () => {}, captureVisibleTab: async () => "", onRemoved: event, onUpdated: event, onActivated: event },
    scripting: { async executeScript({ func, args }) {
      const host = new URL(tab.url).hostname;
      if (!args?.length && !["stepProbe", "agentProbe"].includes(func.name)) return [{ frameId: 0, result: host }];
      if (func.name !== "agentProbe" && func.name !== "stepProbe") w.done.push([func.name, ...copy(args || [])]);
      const r = { fillInPage: page.fill || { filledUser: true, filledPassword: true, filledCode: !!args?.[3] }, fillChangeInPage: { current: true, newFields: 2, user: !!args?.[3] }, cardInPage: args?.[1] ? { filled: ["number"] } : { cardForm: true, host }, shownFrames: [],
        agentProbe: page.probes ? (page.probes.length > 1 ? page.probes.shift() : page.probes[0]) : null, stepProbe: { password: false, code: false } }[func.name];
      return [{ frameId: 0, result: copy(r) }];
    } },
    storage: { session: { get: async (k) => (session.has(k) ? { [k]: copy(session.get(k)) } : {}), set: async (o) => { for (const [k, v] of Object.entries(o)) session.set(k, copy(v)); }, remove: async (k) => { for (const x of [].concat(k)) session.delete(x); } } },
    action: { setBadgeText: async (b) => { w.done.push(["badge", b.text]); }, setBadgeBackgroundColor: async (b) => { w.done.push(["badge", b.color]); }, openPopup: async () => {} }, commands: { onCommand: event }, i18n: { getMessage: () => "" },
  };
  const ctx = vm.createContext({ chrome, URL, TextEncoder, crypto: globalThis.crypto, console, Date: At, queueMicrotask, structuredClone, clearTimeout: (id) => { timers = timers.filter((t) => t.id !== id); },
    setTimeout: (f, ms = 0) => { timers.push({ id: ++n, at: now + ms, f }); return n; } });
  vm.runInContext(code, ctx, { filename: "background.js" });
  // The page's pictures need a browser: one that the list has.
  vm.runInContext('pageCodes = async () => ["cXI="];', ctx);
  const settle = () => new Promise((r) => setImmediate(() => setImmediate(r)));
  // Until the answer is there, and then for `more` ms of the test's clock.
  const run = async (p, more = 0) => { let r, got = false; p.then((x) => { r = x; got = true; }); await settle(); const end = () => now + more; let last = null;
    for (let i = 0; i < 4000; i++) { await settle(); if (got && last === null) last = end(); timers.sort((x, y) => x.at - y.at); const t = timers[0]; if (got && (!t || t.at > last)) { now = Math.max(now, last); break; } if (t) { timers.shift(); now = Math.max(now, t.at); t.f(); } else if (i > 3900) throw new Error("no answer"); }
    return r; };
  const send = (m, from, more) => run(new Promise((yes) => { if (onMessage(m, from, yes) !== true) yes(undefined); }), more);
  w.popup = async (m, more) => { w.alone = m.type === "locked?"; const r = await send({ on: new URL(tab.url).hostname, ...m }, { url: POPUP }, more); w.done.push([m.type, copy(r)]); return r; };
  w.page = (m, more) => { w.alone = true; return send(m, { tab: { ...tab }, frameId: 0, url: tab.url, documentId: "d" }, more); };
  return w;
}

const HOST = "shop.example", AT = `https://${HOST}/login`, M = "m1";
// What a person or a page does; each in a browser of its own. Together they send every line.
const WALKS = {
  async state(go) { await go(AT).popup({ type: "state" }); },
  async locked(go) { await go(AT).popup({ type: "locked?" }); await go(AT).popup({ type: "locked?", locked: false, front: M }); },
  async front(go) { await go(AT).popup({ type: "front", mark: M }); },
  async get_none(go) { await go("https://none.example/").popup({ type: "fill" }); },
  async get(go) { const w = go(AT); await w.popup({ type: "fill" }); await w.popup({ type: "fill-choice", index: 0, username: "alice" }); w.tab.url = `https://www.${HOST}/in`; await w.popup({ type: "state" }); },
  async code_elsewhere(go) { const w = go(AT); await w.popup({ type: "fill" }); await w.popup({ type: "fill-choice", index: 1, username: "bob" }, 1500); await w.popup({ type: "code-ask-status" }, 40000);
    // 9 seconds were left, and the one after it lasts 60: some 40 seconds later it is that one, with what is left of its own time.
    const r = await w.popup({ type: "code-ask-status" }, 30000), over = await w.popup({ type: "code-ask-status" });
    if (!(r.code === "654321" && r.period === 60 && r.remaining > 20 && r.remaining < 35 && over.state === "none")) throw new Error("the next code: " + JSON.stringify([r, over])); },
  async code_runs_out(go) { const w = go(AT); await w.popup({ type: "fill" }, 0); await w.popup({ type: "code-again", index: 0, username: "alice", fill: true }); },
  async owners_code(go) { const w = go(AT); await w.popup({ type: "fill" }); await w.popup({ type: "fill-choice", index: 2, username: "carol" }); for (const username of ["carol", "dave", "erin"]) { await w.popup({ type: "code-ask", username, mark: M }); await w.popup({ type: "code-ask-status" }); } },
  async other_vault(go) { const w = go(AT); await w.popup({ type: "fill" }); await w.popup({ type: "code-ask", username: "gus", mark: "m9" }); await w.popup({ type: "fill-choice", index: 0, username: "alice" }); },
  async search(go) { const w = go(AT); await w.popup({ type: "find", query: " bank " }); await w.popup({ type: "fill-found", username: "dan", password: "pw-d", site: "other.example", mark: M }); },
  async save(go) { await go(AT).popup({ type: "save", username: "new", password: "typed-1" }); },
  async save_page(go) { const w = go(AT); await w.page({ type: "submitted", username: "new", password: "typed-1" }); await w.popup({ type: "save-pending" }); },
  async save_next_page(go) { const w = go(AT); await w.page({ type: "submitted", username: "new", password: "typed-1" }); await w.page({ type: "page" }); },
  async edit(go) { await go(AT).popup({ type: "edit", username: "alice", newUsername: "alma", password: "pw-2", newSite: "new.example", mark: M }); },
  async code_key(go) { await go(AT).popup({ type: "add-code", username: "alice", text: "GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ", mark: M }); },
  async code_picture(go) { await go(AT).popup({ type: "add-code", username: "" }); },
  async cards(go) { const w = go(AT), r = await w.popup({ type: "cards" }); if (r.cards) await w.popup({ type: "fill-card", card: r.cards[0] }); },
  async generate(go) { const w = go(AT); await w.popup({ type: "generate" }); await w.popup({ type: "generate", style: { words: 4, digits: false, special: true, max: 20 } }); },
  async agent_login(go) { const p = { doc: 1, password: 1, error: 0, alerts: 0, marks: 0, code: false }; await go(AT, { probes: [p, p, { ...p, password: 0, code: true }] }).page({ type: "agent-check" }, 8000); },
  async agent_change(go) { await go("https://change.example/").page({ type: "agent-check" }); },
  async agent_none(go) { await go("https://none.example/").page({ type: "agent-check" }); },
  async agent_no_fields(go) { await go(AT, { fill: {} }).page({ type: "agent-check" }); },
  async agent_sign_up(go) { await go(AT, { fill: { signUp: true } }).page({ type: "agent-check" }); },
  async agent_moved(go) { await go(AT, { fill: { moved: true } }).page({ type: "agent-check" }); },
  async agent_refused(go) { await go(AT, { fill: { found: true } }).page({ type: "agent-check" }); },
  async agent_other_frame(go) { await go(AT, { fill: { frames: ["login.other.example"] } }).page({ type: "agent-check" }); },
};
async function walk(code, lines) {
  const all = [];
  for (const [name, f] of Object.entries(WALKS)) { const seen = []; try { await f((url, page) => { const w = world(code, lines, url, page); seen.push(w); return w; }); } catch (e) { all.push({ name, fell: String(e.message || e) }); } for (const w of seen) all.push({ name, ...w, tab: undefined }); }
  return all;
}
const told = (all) => same(all.map(({ name, done, sent, fell }) => ({ name, done, sent, fell })));
/** What is wrong with that worker. */
async function faults(code) {
  const all = await walk(code, list), out = [], sent = new Set(all.flatMap((w) => (w.sent || []).map(same)));
  for (const w of all) { if (w.fell) out.push(`${w.name}: ${w.fell}`); for (const m of w.none || []) out.push(`${w.name}: not in the list: ${JSON.stringify(m)}`); for (const m of w.starts || []) out.push(`${w.name}: nobody asked, and the app would be started: ${JSON.stringify(m)}`); }
  for (const l of list) if (!sent.has(same(l.m))) out.push(`never sent: ${JSON.stringify(l.m)}`);
  return { all, out };
}
export { list, faults, walk, told, source, popup, same };

if (process.argv.includes("--broken")) {
  // One for each kind: a name of what is sent, or its kind. The first place it stands in.
  const BROKEN = { status: ['native({ type: "status" })', 'native({ type: "state" })'], front: ['t: "front", mark }', 't: "front", vault: mark }'], query: ['type: "query", host }', 'type: "query", site: host }'], find: ['type: "find", query }', 'type: "find", text: query }'],
    save: ['type: "save", host, username, password };', 'type: "save", host, user: username, password };'], edit: ["new_username:", "newUsername:"], "add-code": ["images, text }, msg.mark", "pictures: images, text }, msg.mark"], cards: ['native({ type: "cards", host })', 'native({ type: "card", host })'],
    generate: ["{ style: msg.style }", "{ options: msg.style }"], used: ["{ on: host }", "{ page: host }"], "code-ask": ['type: "code-ask", host, username }', 'type: "code-ask", host, name: username }'], "code-ask-status": ['type: "code-ask-status", id }', 'type: "code-ask-status", ask: id }'],
    "agent-fill": ['type: "agent-fill", host }', 'type: "agent-fill", page: host }'], "agent-filled": ["current_password: !!x.filledPassword", "password: !!x.filledPassword"], "agent-sites": ['type: "agent-sites", hosts: ask }', 'type: "agent-sites", sites: ask }'] };
  const kinds = new Set(list.map((l) => l.m.type));
  if ((await faults(source)).out.length) throw new Error("the worker as it is has faults");
  let caught = 0;
  for (const k of kinds) {
    const [a, b] = BROKEN[k] || [];
    if (!a || !source.includes(a)) { console.log(`NO FAULT for ${k}`); continue; }
    const { out } = await faults(source.replace(a, () => b));
    if (out.length) { caught++; console.log(`caught: ${k}: ${a} -> ${b}`); } else console.log(`NOT CAUGHT: ${k}: ${a} -> ${b}`);
  }
  console.log(`${caught} of ${kinds.size} kinds of message: a fault is noticed`);
  process.exit(caught === kinds.size ? 0 : 1);
}

// What the app says and the extension does without, as the released one does.
const UNREAD = new Set(["status: homes.home", "front: homes.home", "front: locked", "query: credentials.site", "agent-filled: ok"]);
const { all, out } = await faults(source), as = told(all);
// Each field of each reply, one at a time, under another name.
const fields = (x, at = []) => (Array.isArray(x) ? x.flatMap((y, i) => fields(y, [...at, i])) : x && typeof x === "object" ? Object.entries(x).flatMap(([k, v]) => [[...at, k], ...fields(v, [...at, k])]) : []);
const seen = new Map();
for (const [i, l] of list.entries()) for (const f of fields(l.r)) {
  const name = `${l.m.type}: ${f.filter((k) => typeof k === "string").join(".")}`, r = structuredClone(l.r);
  if (seen.get(name)) continue;
  let o = r; for (const k of f.slice(0, -1)) o = o[k];
  o["not_" + f.at(-1)] = o[f.at(-1)]; delete o[f.at(-1)];
  seen.set(name, told(await walk(source, list.with(i, { m: l.m, r }))) !== as && new RegExp(`[.?{,\\s]${f.at(-1)}\\b`).test(source + popup));
}
for (const [name, yes] of seen) if (yes === UNREAD.has(name)) out.push(yes ? `read after all: ${name}` : `a field that nothing reads: ${name}`);
for (const x of out) console.log(`WRONG ${x}`);
console.log(`${list.length} messages with their replies, ${new Set(list.map((l) => l.m.type)).size} kinds; ${seen.size} fields of the replies; ${out.length} wrong`);
process.exit(out.length ? 1 : 0);

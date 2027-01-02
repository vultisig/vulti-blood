#!/usr/bin/env node
// The browser extension beside the released one, in one browser and against apps of the test's own (app.py): neither the real app nor a vault is in it.
//   run.mjs CLONE BROWSER [--firefox] [--broken] PART ...      CLONE: vultisig/vulti at v26.9. BROWSER: the program. PART:
//   both     the two in one profile: each fills from its own app, and neither is asked for the other's
//   update   the released one becomes ours, under its own id and host, as the stores do it: files replaced (all), and by a signed package and an update address (Chromium, --crx)
//            --over OLD NEW: a build of ours over an older one of ours, both as the unpacked try zip (Firefox: the unpacked .xpi), under our id and host
//   look     every page of the popup in both, light and dark, eleven languages: the same boxes, words, letters; with the colours put back the same picture
//   faults   the app killed, silent, slow, half an answer, no program; the page without a network: what the popup says in both, and that it goes on after
//   odd      made-up odd answers and odd pages, --n of them: nothing uncaught, no secret in a page that is not the login's
//   secrets  where a password, a code or a card number lies after a fill: storage, the profile's files, the clipboard, the consoles, the processes' memory; both
//   speed    the popup usable, Get to filled, both by turns
//   reader   what a screen reader is given: name, role and order of each thing that can be pressed, in both
import fs from "node:fs"; import path from "node:path";
import { apps, copy, open, own, READY, root, site, sleep, work } from "./lib.mjs";
const argv = process.argv.slice(2), flag = (f) => { const i = argv.indexOf(f); if (i < 0) return false; argv.splice(i, 1); return true; }, opt = (f, d) => { const i = argv.indexOf(f); return i < 0 ? d : argv.splice(i, 2)[1]; };
const firefox = flag("--firefox"), broken = flag("--broken"), crx = flag("--crx"), over = (() => { const i = argv.indexOf("--over"); return i < 0 ? null : argv.splice(i, 3).slice(1); })(), out = opt("--out", ""), n = Number(opt("--n", 200)), seed = Number(opt("--seed", 1));
const [clone, bin, ...parts] = argv; if (!parts.length) { console.error("run.mjs CLONE BROWSER [--firefox] PART ..."); process.exit(2); }
let bad = 0, good = 0; const check = (yes, what, got) => { yes ? good++ : bad++; console.log(`${yes ? "ok  " : "FAIL"} ${what}${yes ? "" : "   " + JSON.stringify(got)?.slice(0, 900)}`); return yes; };
const RID = firefox ? "vulti@vulti.app" : "lpoabbcehnneneflmhfkmfahdhieedgm", OID = firefox ? "vulti-blood@vulti.app" : own("id");
const ourSource = path.join(work, "ours-src"); own("make", ourSource);
const released = (o = {}) => ({ name: "released", id: RID, ...copy("released", `${clone}/extension`, { firefox, gecko: RID, ...o }) });
const ours = (o = {}) => ({ name: "ours", id: OID, ...copy("ours", o.from || ourSource, { firefox, gecko: OID, ...o }) });
const S = await site(); let B = null;
/** A browser with these in it and an app for each. */
async function start(ext, o = {}) {
  const A = apps(); for (const x of ext) A.set(x.name, { who: x.name });
  B = await open(bin, ext, { firefox, ...o, hosts: (folder) => { for (const x of ext) A.install(x.name, x.host, x.id, folder, firefox); o.more?.(folder, A); } });
  return [B, A];
}
const boxes = (t) => t.eval(`Object.fromEntries([...document.querySelectorAll("input")].map((e) => [e.id, e.value]))`);
/** Get pressed in the popup, and what came of it. */
async function get(b, name, t) { const p = await b.popup(name, t); if (!(await p.pressed(["account-get", "get"]))) throw new Error("no Get to press"); await p.wait("txt('account-filled') || txt('account-status') || txt('status') || vis('list-page')"); return p; }
const secret = (who, user = `${who}-user`) => `Pw-${who}-${user}-tangerine`;
const PART = {};

PART.both = async () => {
  const ext = [released(), ours({ edit: (m, to) => { if (broken) fs.writeFileSync(`${to}/background.js`, fs.readFileSync(`${to}/background.js`, "utf8").replace(/NATIVE_HOST = "[^"]*"/, 'NATIVE_HOST = "com.vulti.host"')); } })];
  if (broken) ext[1].host = "not.asked";
  const [b, A] = await start(ext, broken ? { more: (folder) => { const f = `${folder}/com.vulti.host.json`, j = JSON.parse(fs.readFileSync(f)); (j.allowed_origins || j.allowed_extensions).push(firefox ? OID : `chrome-extension://${OID}/`); fs.writeFileSync(f, JSON.stringify(j)); } } : {});
  const both = ["released", "ours"], other = { released: "ours", ours: "released" };
  check(b.base.released !== b.base.ours, "two extensions, two addresses", b.base);
  for (const order of [both, [...both].reverse()]) for (const name of order) {
    const t = await b.page(S.at("login")); for (const x of both) A.clear(x);
    const p = await get(b, name, t), v = await boxes(t), said0 = await p.is("document.body.innerText"); await sleep(400);
    check(v.u === `${name}-user` && v.p === secret(name), `${name}: Get fills its own app's login`, [v, said0, A.log(name).map((x) => x.m?.type)]);
    check(!A.log(other[name]).some((x) => ["query", "used", "cards", "find"].includes(x.m?.type)), `${name}: the other's app is asked for no login by it`, A.log(other[name]).map((x) => x.m));
    const said = await t.eval("[window.said, window.sent || 0]"); check(!said[0].some((x) => x[0] === "error") && said[1] <= 1 && said[0].filter((x) => x[0] === "p" && x[1]).every((x) => x[1] === secret(name)), `${name}: one hand in the page's boxes, the form sent once at most`, said);
    await p.close(); await t.close();
  }
  // Both on one page, one after the other: the second one's login is there then, whole.
  const t = await b.page(S.at("plain")); await (await get(b, "released", t)).close(); await t.go(S.at("plain")); await (await get(b, "ours", t)).close(); const v = await boxes(t);
  check(v.u === "ours-user" && v.p === secret("ours"), "one after the other in one tab: no mixture of two logins", v);
  // The page of the first is not that of the second: neither holds the other's login.
  let p = await b.popup("released", t); const r = await p.is("txt('account-name') + txt('get-label')"); check(!r.includes("ours"), "the released popup knows nothing of ours", r); await p.close(); await t.close();
  // A login typed by hand: each offers it for its own app, and Save in one saves there alone.
  const u = await b.page(S.at("none")); await u.eval(`(() => { for (const [i, x] of [["u", "typed"], ["p", "Typed-by-hand-1"]]) { const e = document.getElementById(i); e.focus(); e.value = x; e.dispatchEvent(new Event("input", { bubbles: true })); e.dispatchEvent(new Event("change", { bubbles: true })); } document.querySelector("button").click(); })()`); await sleep(700);
  for (const x of both) A.clear(x);
  p = await b.popup("ours", u); const offered = await p.wait("vis('pending')", 2000); if (offered) { await p.press("pending-save"); await sleep(700); } await p.close();
  check(offered && A.log("ours").some((x) => x.m?.type === "save" && x.m.password === "Typed-by-hand-1") && !A.log("released").some((x) => x.m?.type === "save"), "a typed login: Save in ours goes to our app alone", [offered, A.log("released").map((x) => x.m?.type)]);
  p = await b.popup("released", u); const still = await p.wait("vis('pending')", 2000); await p.close(); check(still, "and the released one still offers it to its own", still);
  if (!firefox) { const keys = {}; for (const x of both) keys[x] = (await b.harness[x].eval("chrome.commands.getAll()")).find((c) => c.name === "fill")?.shortcut; console.log(`     the keys: released "${keys.released}", ours "${keys.ours}"`); check(!keys.ours || keys.ours !== keys.released, "no key is in both", keys); }
  b.end();
};
for (const f of fs.readdirSync(import.meta.dirname).filter((x) => /^part-.*\.mjs$/.test(x)).sort()) Object.assign(PART, (await import(`./${f}`)).default({ check, start, released, ours, get, boxes, secret, S, bin, firefox, broken, out, n, seed, clone, RID, OID, ourSource, crx, over }));
for (const x of parts) { if (!PART[x]) { console.error(`no part ${x}`); process.exit(2); } console.log(`-- ${x}: ${path.basename(bin)}`); try { await PART[x](); } catch (e) { check(false, `${x} ran to its end`, String(e.stack || e)); } finally { try { B?.end(); } catch {} } }
S.end(); console.log(`${good} of ${good + bad} checks: ${parts.join(" ")}`); await sleep(300); process.exit(bad ? 1 : 0);

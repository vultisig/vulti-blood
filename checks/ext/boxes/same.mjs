// Which box is which: the page functions of the extension that ships against the released ones of v26.9, on the same live pages in a real Chromium.
//
//   node same.mjs <clone of vultisig/vulti at v26.9> [--extension FOLDER] [--forms N] [--seed N] [--no-sites] [--broken]
//
// Both stay as they are but for this: what they would type into is said, not typed. Pages: every page and step of the released flows/sites, each frame of them, and --forms
// made-up forms (hidden, faded, shadow roots, words of the rules and beside them). One difference is meant: a card is not typed into a box that a person cannot see (faded out,
// tiny, off the page). Where the two differ on a card, both are asked again with those boxes switched off, and then have to say the same; the count is told.
// --broken: copies of ours with one fault each, which have to differ on the made-up forms. Exit 0: no other difference. Needs Playwright's Chromium.
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { createRequire } from "node:module";
const { chromium } = createRequire(import.meta.url)("playwright");
const clone = process.argv[2], opt = (n, d) => { const i = process.argv.indexOf(n); return i < 0 ? d : process.argv[i + 1]; };
const forms = +opt("--forms", 4000), here = path.dirname(fileURLToPath(import.meta.url));

const released = fs.readFileSync(path.join(clone, "extension/background.js"), "utf8"), ours = fs.readFileSync(path.join(opt("--extension", path.join(here, "../../../blood/ext/browser")), "background.js"), "utf8");
const fn = (s, name) => { const i = s.indexOf(`function ${name}(`), j = s.indexOf("\n}\n", i); if (i < 0) throw new Error(name); return s.slice(i, j + 3); };
const swap = (s, a, b) => { if (s.split(a).length !== 2) throw new Error("not as expected: " + a); return s.replace(a, () => b); };
const cut = (s, a, b) => { const i = s.indexOf(a), j = s.indexOf(b, i); if (i < 0 || j < 0) throw new Error("not as expected: " + a); return s.slice(0, i) + s.slice(j); };
const anyway = (s) => s.replaceAll('location.protocol !== "https:"', "false").replaceAll('location.protocol === "https:"', "true"); // a page of a test may be plain http
const picks = (bg) => {
let login = anyway(fn(bg, "fillInPage"));
login = swap(login, "signUp(pw || user)) return { signUp: true };", "signUp(pw || user)) made = true;");
login = swap(login, "  if (agent && !codeOnly", "  let made = false;\n  if (agent && !codeOnly");
login = swap(login, "  const found = !!(pw", '  return { user, password: pw || null, code: codeField, digits: codeBoxes, signUp: made, single: passwords.length <= 1, fresh: !!(pw && (pw.autocomplete === "new-password" || /new|confirm|create|choose/i.test(`${pw.name} ${pw.id} ${pw.placeholder}`))), codes: looksLikeCode };\n  const found = !!(pw');
let card = anyway(fn(bg, "cardInPage"));
card = swap(card, "  if (!card) return { cardForm", "  return { has, fields };\n  if (!card) return { cardForm");
let change = anyway(fn(bg, "fillChangeInPage"));
change = cut(change, "  cur.forEach((el) => set(el, current));", "  // A new login (a sign-up form): the username typed");
change = swap(change, "    if (user) set(user, username);\n", "");
change = swap(change, "  const frames = deep", "  return { current: cur, new: neu, secrets: pws, user };\n  const frames = deep");
return `(() => { ${login}\n${card}\n${change}\n${fn(bg, "stepProbe")}
  const at = (els, el) => (el ? els.indexOf(el) : -1), h = location.hostname;
  return (els, how, a) => {
    let o;
    if (how === 0) { o = fillInPage(h, a.username, "x", a.code, a.codeOnly, false, false, a.agent);
      if (!o.moved) o = { user: at(els, o.user), password: at(els, o.password), code: at(els, o.code), digits: o.digits.map((e) => at(els, e)), signUp: o.signUp, single: o.single, fresh: o.fresh, codes: els.map((e, i) => (e.placeholder !== undefined && o.codes(e) ? i : -1)).filter((i) => i >= 0) }; }
    if (how === 1) o = stepProbe();
    if (how === 2) { o = cardInPage([h], null, a.provider ? [h] : []); if (!o.moved) o = { has: o.has, fields: o.fields.map((f) => [at(els, f.el), f.kind]) }; }
    if (how === 3) { o = fillChangeInPage(h, a.current, "n", a.username, a.was); if (!o.moved) o = { current: o.current.map((e) => at(els, e)), new: o.new.map((e) => at(els, e)), secrets: o.secrets.map((e) => at(els, e)), user: at(els, o.user) }; }
    return o;
  };
})()`;
};
// A name in quotes is a fault of one place; each has to be seen.
const BROKEN = [["passcode|verif|backup.?code", "passcode|verif"], ["el.maxLength >= 4 && el.maxLength <= 10", "el.maxLength >= 4 && el.maxLength <= 9"], ['p.autocomplete !== "new-password") || passwords[0]', 'p.autocomplete !== "") || passwords[0]'],
  ["ones.length === code.length", "ones.length >= code.length"], ["up < 6 && !buttons(area)", "up < 1 && !buttons(area)"], ["!pwCode(p)).length >= 2", "!pwCode(p)).length >= 3"], ['label(el).replace(/\\S+@\\S+/g, " ")', "label(el)"],
  ['(f.el.type !== "password" || f.kind === "cvv")', '(f.el.type !== "password")'], ["said.length <= 80", "said.length <= 40"], ["el !== month && v.length >= 3", "v.length >= 3"], ["pws.slice(1, 3)", "pws.slice(1, 2)"], ["at > 0 && rest.includes(pws[at - 1])", "at > 1 && rest.includes(pws[at - 1])"],
  ["at && up < 3; up++, at", "at && up < 1; up++, at"], ['el.autocomplete === "username" && (email || el.type !== "email")', 'el.autocomplete === "username"'], ["shown(el) && !el.disabled && !el.readOnly;", "shown(el) && !el.disabled;"], ['el.autocomplete !== "new-password")', 'el.autocomplete !== "")']];
const broken = process.argv.includes("--broken") ? BROKEN.map(([a, b]) => { if (!ours.includes(a)) throw new Error("no such place: " + a); return { a, b, code: picks(ours.replace(a, () => b)), seen: 0 }; }) : [];
const inPage = `(() => { const theirs = ${picks(released)}, ours = ${picks(ours)}, bad = [${broken.map((b) => b.code).join(",\n")}];
  const deep = (root) => { const out = [...root.querySelectorAll("input, select, textarea")]; for (const el of root.querySelectorAll("*")) if (el.shadowRoot) out.push(...deep(el.shadowRoot)); return out; };
  const seen = (el) => { if (el.tagName === "SELECT") return true; const r = el.getBoundingClientRect(); return r.width >= 8 && r.height >= 8 && r.right + scrollX > 0 && r.bottom + scrollY > 0 && getComputedStyle(el).opacity !== "0" && el.checkVisibility({ opacityProperty: true, visibilityProperty: true }); };
  const same = (x, y) => JSON.stringify(x) === JSON.stringify(y);
  globalThis.vbSame = (asks) => { const els = deep(document);
    return asks.map(([how, a]) => {
      let o = theirs(els, how, a), p = ours(els, how, a), meant = false;
      const faults = bad.map((f) => !same(f(els, how, a), p));
      if (how === 2 && !same(o, p)) { const off = els.filter((el) => !el.disabled && !seen(el)); off.forEach((el) => { el.disabled = true; }); const x = theirs(els, how, a), y = ours(els, how, a); off.forEach((el) => { el.disabled = false; }); if (off.length && same(x, y) && same(y, p)) { meant = true; o = p; } }
      return { o, p, meant, faults, n: els.length, what: same(o, p) ? 0 : els.map((e) => e.outerHTML.slice(0, 200)) };
    }); };
})()`;
const asks = [];
for (const username of ["ana@example.com", "5550101", "", "a-very-long-user-name-of-somebody@a-long-company.example.com"]) for (const code of ["", "123456", "12345678"]) for (const [codeOnly, agent] of [[false, false], [true, false], [false, true]]) if (username || code) asks.push([0, { username, code, codeOnly, agent }]);
asks.push([1, {}], [2, {}], [2, { provider: true }]);
for (const current of ["", "old"]) for (const username of ["", "ana", "ana@example.com"]) for (const was of username ? ["", "bob", "bob@example.com"] : [""]) asks.push([3, { current, username, was }]);

const count = { meant: 0, pages: 0, gone: 0, frames: 0, asks: 0, moved: 0, boxes: 0, named: {} }, wrong = [];
const names = ["login", "step", "card", "change"];
async function judge(frame, where) {
  let r;
  const soon = (x) => Promise.race([x, new Promise((_, no) => setTimeout(() => no(new Error("no answer")), 15000))]);
  try { await soon(frame.evaluate(inPage)); r = await soon(frame.evaluate((a) => vbSame(a), asks)); } catch (e) { if (/navigation|destroyed|detached|closed|no answer/i.test(String(e))) { count.gone++; if (/no answer/.test(e)) console.log(`no answer: ${where}`); return false; } throw e; }
  count.frames++;
  r.forEach(({ o, p, n, what, meant, faults }, i) => {
    const [how, a] = asks[i];
    count.asks++; count.boxes += n; if (meant) count.meant++;
    faults.forEach((x, k) => { if (x) broken[k].seen++; });
    if (JSON.stringify(o) !== JSON.stringify(p)) return void wrong.push({ where, how, a, o, p, what });
    if (o.moved) { count.moved++; return; }
    const some = how === 0 ? (o.signUp ? "sign-up" : o.password >= 0 || o.user >= 0 || o.code >= 0 || o.digits.length ? "login" : null) : how === 1 ? (o.password || o.code ? "step" : null) : how === 2 ? (o.fields.length ? "card" : null) : o.new.length || o.current.length || o.user >= 0 ? "change" : null;
    if (some) count.named[some] = (count.named[some] || 0) + 1;
  });
  return true;
}
const all = async (page, where) => { count.pages++; for (const f of page.frames()) if (/^https?:/.test(f.url())) await judge(f, `${where} ${f.url()}`); };

const browser = await chromium.launch({ executablePath: process.env.VULTI_BROWSER || "/opt/pw-browsers/chromium", args: ["--host-resolver-rules=MAP *.vulti.test 127.0.0.1, MAP *.vultipay.test 127.0.0.1", "--ignore-certificate-errors", "--no-proxy-server"] });
if (!process.argv.includes("--no-sites")) {
  const { start } = await import(path.resolve(clone, "flows/sites/server.mjs")), { SITES, ACCOUNT } = await import(path.resolve(clone, "flows/sites/catalog.mjs"));
  await start({});
  const todo = [...SITES];
  let sites = 0;
  await Promise.all(Array.from({ length: 6 }, async () => {
    for (let v; (v = todo.shift());) {
      const c = await browser.newContext({ ignoreHTTPSErrors: true }), page = await c.newPage(), base = v.scheme === "http" ? `http://${v.host}:8470` : `https://${v.host}:8471`;
      page.on("dialog", (d) => d.dismiss().catch(() => {}));
      const see = async (p) => { await page.goto(base + p, { waitUntil: "load" }).catch(() => {}); await all(page, v.id + " " + p); await page.waitForTimeout(700); await all(page, v.id + " " + p + " later"); };
      await see("/");
      // On through the sign-in as a person would go.
      await see("/login");
      for (let k = 0; k < 3; k++) {
        for (const f of page.frames()) for (const [role, value] of [["user", ACCOUNT.username], ["pw", ACCOUNT.password]]) for (const b of await f.locator(`[data-role="${role}"]:visible`).all().catch(() => [])) await b.fill(value, { timeout: 300 }).catch(() => {});
        for (const f of page.frames()) { const b = f.locator("[data-submit]:visible").first(); if (await b.count().catch(() => 0)) { await b.click({ timeout: 500 }).catch(() => {}); break; } }
        await page.waitForTimeout(700); await all(page, `${v.id} sign-in ${k + 1}`);
      }
      for (const p of ["/signup", "/signup/verify", "/__signin?next=/account/password", "/__signin?next=/2fa/setup", "/forgot", "/forgot/code", "/checkout", "/home"]) await see(p);
      sites++; if (process.argv.includes("--tell")) console.log(v.id, count.frames); await c.close();
    }
  }));
  if (!count.named.login) throw new Error("no login on any site");
  console.log(`${sites} sites: ${JSON.stringify(count)}, ${wrong.length} differences`);
}

// Made-up forms, always the same for a seed.
let seed = +opt("--seed", 1);
const rnd = (n) => { seed = (Math.imul(seed, 1103515245) + 12345) >>> 0; return (seed >>> 8) % n; }, one = (l) => l[rnd(l.length)], maybe = (n, s) => (rnd(n) ? "" : s);
const W = ["user", "username", "userName", "login", "email", "e-mail", "Email address", "name@company.com", "phone", "tel", "mobile", "pass", "password", "passwd", "newPassword", "new_password", "oldpass", "txtOldPassword", "current", "cur-pwd", "confirmPassword", "password2", "Password again", "Re-enter password", "retype", "delete", "PlaceHolder1", "otp", "code", "token", "verification", "backup code", "totp", "one-time", "search", "q", "zip code", "card number", "cardnumber", "ccnum", "cc-num", "cvv", "CVC", "security code", "Card Verification Number (CVN)", "expiry", "exp-date", "exp_month", "expYear", "expirationMM", "MM / YY", "mm-yyyy", "name on card", "cardholder", "holder name", "first name", "Surname", "company", "handle", "nick", "user id", "account", "x", "\u212aey", "\u0130d", "Stra\u00dfe", "\ud83d\ude00", "\u00a0pw\u00a0", "a\nb", "card no", "debit card number", "close account", "Verify", "newsletter", "discard", "cidade", "pwdNew", "present", "existing-password"];
const AC = ["username", "email", "tel", "current-password", "new-password", "one-time-code", "cc-number", "cc-csc", "cc-exp", "cc-exp-month", "cc-exp-year", "cc-name", "off", "on", "section-a billing cc-number", "nonsense", "name", "webauthn", "username webauthn", "CC-CSC"];
const words = () => Array.from({ length: 1 + rnd(3) }, () => one(W)).join(one([" ", " ", "_", "-", ""]));
const esc = (s) => s.replace(/&/g, "&amp;").replace(/"/g, "&quot;").replace(/</g, "&lt;");
const style = () => maybe(9, ` style="${one(["display:none", "visibility:hidden", "opacity:0", "width:4px;height:4px;padding:0;border:0", "position:absolute;left:-900px", "opacity:0.5"])}"`);
let ids = 0;
function box() {
  const id = maybe(2, `${words()}`), k = rnd(12);
  const common = `${id && ` id="${esc(id)}"`}${maybe(2, ` name="${esc(words())}"`)}${maybe(4, ` autocomplete="${one(AC)}"`)}${maybe(5, ` aria-label="${esc(words())}"`)}${maybe(8, ` title="${esc(words())}"`)}${style()}${maybe(14, " disabled")}`;
  if (k === 0) { const y = 20 + rnd(20), four = rnd(2), l = one([Array.from({ length: 12 }, (_, i) => one([i + 1, String(i + 1).padStart(2, "0")])), Array.from({ length: 2 + rnd(9) }, (_, i) => (four ? 2000 : 0) + y + i), ["US", "DE", "FR"], Array.from({ length: 11 + rnd(3) }, (_, i) => i + 1)]); return `<select${common}>${maybe(2, "<option value=''></option>")}${l.map((o) => `<option${maybe(3, ` value="${o}"`)}>${o}</option>`).join("")}</select>`; }
  if (k === 1) return `<textarea${common}></textarea>`;
  const type = one(["text", "text", "password", "password", "password", "email", "tel", "number", null, "hidden", "checkbox", "submit", "search", "TEXT", "bogus", "Password", "date"]);
  const b = `<input${type === null ? "" : ` type="${type}"`}${common}${maybe(3, ` placeholder="${esc(words())}"`)}${maybe(5, ` maxlength="${one([1, 3, 4, 5, 6, 7, 10, 20, 40])}"`)}${maybe(7, ' inputmode="numeric"')}${maybe(16, " readonly")}${maybe(8, ` value="${one(["bob", "bob@example.com", "x", " BOB "])}"`)}>`;
  const said = () => esc(words());
  return one([() => b, () => `<label>${said()} ${b}</label>`, () => `<label${id && ` for="${esc(id)}"`}>${said()}</label>${b}`, () => `<div><span>${said()}</span>${b}</div>`, () => `<p>${said()}</p><div><div>${b}</div></div>`, () => `<div>${"long text ".repeat(rnd(16))}${said()}${b}</div>`])();
}
const row = () => `<div>${Array.from({ length: one([4, 6, 6, 8]) }, () => `<input maxlength="1"${maybe(2, ' type="tel"')}>`).join("")}</div>`;
// A card's number and two lists that say nothing of themselves, their months as 1 or as 01.
const lists = () => { const two = rnd(2), four = rnd(2), l = (a) => `<select>${maybe(2, "<option value=''>-</option>")}${a.map((o) => `<option value="${o}">${o}</option>`).join("")}</select>`, m = l(Array.from({ length: 12 }, (_, i) => (two ? String(i + 1).padStart(2, "0") : i + 1))), y = l(Array.from({ length: 3 + rnd(9) }, (_, i) => (four ? 2026 : 26) + i));
  return `<input autocomplete="cc-number"><div>${rnd(4) ? m + y : y + m}</div>`; };
const button = () => one(["button", "button", 'button type="button"', 'div role="button"', "a"]).replace(/^(\S+)(.*)$/, (_, t, a) => `<${t}${a}${style()}>${esc(one(["Sign in", "Log in", "Continue", "Next", "Sign up", "Create your account", "Continue with Google", "Register", "Join now", "Get started", "Save", "Pay", "Cancel", words()]))}</${t}>`);
function part(depth) {
  const inner = Array.from({ length: 1 + rnd(5) }, () => (depth < 3 && !rnd(5) ? part(depth + 1) : !rnd(6) ? button() : !rnd(25) ? row() : !rnd(40) ? lists() : box())).join(one(["", "\n", " "]));
  const k = rnd(9);
  if (k < 3 && depth < 2) return `<form${maybe(3, ` id="${one(["signup", "login-form", "register", "f", "create-account"])}"`)}${maybe(4, ` action="/${one(["signin", "signup", "pay", "session"])}"`)}${maybe(5, ` class="${esc(words())}"`)}>${inner}</form>`;
  if (k === 3) return `<div data-shadow>${inner}</div>`;
  return `<div${style()}>${maybe(3, esc(words()))}${inner}</div>`;
}
const page = await (await browser.newContext()).newPage();
await page.route("https://forms.test/**", (r) => r.fulfill({ contentType: "text/html", body: "<!doctype html><html><head></head><body></body></html>" }));
await page.goto("https://forms.test/");
const from = wrong.length;
for (let i = 0; i < forms; i++) {
  const html = Array.from({ length: 1 + rnd(3) }, () => part(0)).join("") + maybe(12, `<iframe src="https://forms.test/f" width="50" height="50"></iframe>`);
  await page.evaluate((h) => {
    document.body.innerHTML = h;
    const open = (root) => { for (const el of [...root.querySelectorAll("[data-shadow]")]) if (!el.shadowRoot) { const s = el.attachShadow({ mode: "open" }); s.append(...el.childNodes); open(s); } };
    open(document);
  }, html);
  count.pages++;
  if (!(await judge(page.mainFrame(), `form ${i}`))) throw new Error(`form ${i} was not judged`);
}
console.log(`${forms} forms: ${wrong.length - from} differences`);
console.log(`${JSON.stringify(count)}: ${wrong.length} differences, ${count.meant} more as meant`);
for (const x of wrong.slice(0, +opt("--show", 5))) console.log(`DIFFERENT ${x.where} ${names[x.how]} ${JSON.stringify(x.a)}\n  released ${JSON.stringify(x.o)}\n  ours     ${JSON.stringify(x.p)}\n  ${(x.what || []).map((h, i) => `${i} ${h}`).join("\n  ")}`);
for (const b of broken) console.log(`${b.seen ? "caught" : "NOT CAUGHT"}: ${b.a} -> ${b.b}: ${b.seen}`);
await browser.close();
process.exit(wrong.length || broken.some((b) => !b.seen) ? 1 : 0);

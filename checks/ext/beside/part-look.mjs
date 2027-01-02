// look and reader: the popup's pages, walked the same way in both extensions.
import fs from "node:fs"; import path from "node:path";
import zlib from "node:zlib";
import { sleep, READY, root } from "./lib.mjs";
/** The pixels of a PNG of eight bits a colour, as Chromium writes them. */
function pixels(b) { let at = 8, w, h, n; const d = []; while (at < b.length) { const l = b.readUInt32BE(at), t = b.toString("latin1", at + 4, at + 8), x = b.subarray(at + 8, at + 8 + l); if (t === "IHDR") { w = x.readUInt32BE(0); h = x.readUInt32BE(4); n = x[9] === 6 ? 4 : 3; } if (t === "IDAT") d.push(x); at += l + 12; }
  const z = zlib.inflateSync(Buffer.concat(d)), s = w * n, o = Buffer.alloc(s * h); for (let y = 0; y < h; y++) { const f = z[y * (s + 1)]; for (let i = 0; i < s; i++) { const a = i >= n ? o[y * s + i - n] : 0, u = y ? o[(y - 1) * s + i] : 0, c = i >= n && y ? o[(y - 1) * s + i - n] : 0, p = a + u - c, q = [a, u, c].reduce((m, v) => Math.abs(p - v) < Math.abs(p - m) ? v : m);
    o[y * s + i] = z[y * (s + 1) + 1 + i] + [0, a, u, (a + u) >> 1, q][f]; } } return { w, h, n, o }; }
/** How many pixels are not the same; without end when one is far off. Two runs of one page differ in the edges of a few letters. */
const off = (a, b) => { const x = pixels(a), y = pixels(b); if (x.w !== y.w || x.h !== y.h || x.n !== y.n) return Infinity; let k = 0; for (let i = 0; i < x.o.length; i += x.n) { const d = Math.max(...[0, 1, 2].map((j) => Math.abs(x.o[i + j] - y.o[i + j]))); if (d > 64) return Infinity; if (d) k++; } return k; };
/** The popup's colours are the app's (`ink`), and a line can be seen on what it lies on, as well as in the released popup. */
function colours(c, html, released) {
  // The gold row of the two tables: accent, ground, words, the quieter ones (a fifth darker in the light theme, tones.blood) and the error.
  const tones = fs.readFileSync(path.join(root, "blood/ui_app/screens/tones.blood"), "utf8"), rows = tones.split("pub const ").slice(1, 3).map((t) => [...t.matchAll(/\n    \[(0x[^\]]*)\]/g)][5][1].split(", ").map((x) => "#" + x.slice(2).toLowerCase()));
  const errors = /error: rgb\(if dark \{ 0x(\w{6}) \} else \{ 0x(\w{6}) \}\)/.exec(tones).slice(1).map((x) => "#" + x.toLowerCase()), darker = (x) => "#" + [1, 3, 5].map((i) => Math.round(parseInt(x.slice(i, i + 2), 16) * 0.8).toString(16).padStart(2, "0")).join("");
  const want = (dark) => ({ accent: rows[dark][0], bg: rows[dark][4], fg: rows[dark][5], muted: dark ? rows[1][6] : darker(rows[0][6]), error: errors[1 - dark] });
  const of = (h) => [...h.matchAll(/:root \{([^}]*)\}/g)].slice(0, 2).map((x) => Object.fromEntries([...x[1].matchAll(/--([a-z-]+):\s*(#[0-9a-f]{6})/g)].map((y) => [y[1], y[2]])));
  const light = (x) => { const v = [1, 3, 5].map((i) => parseInt(x.slice(i, i + 2), 16) / 255).map((y) => y <= 0.04045 ? y / 12.92 : ((y + 0.055) / 1.055) ** 2.4); return 0.2126 * v[0] + 0.7152 * v[1] + 0.0722 * v[2]; }, on = (a, b) => { const [x, y] = [light(a), light(b)].sort((p, q) => p - q); return (y + 0.05) / (x + 0.05); };
  const mine = of(html), theirs = of(released);
  for (const dark of [0, 1]) { const wrong = Object.entries(want(dark)).filter(([k, x]) => mine[dark][k]?.toLowerCase() !== x).map(([k, x]) => `${k} ${mine[dark][k]}, the app's ${x}`);
    c.check(!wrong.length, `${dark ? "dark" : "light"}: the popup's colours are the app's`, wrong);
    const a = on(mine[dark].line, mine[dark].card), b = on(theirs[dark].line, theirs[dark].card); c.check(a >= b, `${dark ? "dark" : "light"}: a line between two rows is seen as well as in the released popup: ${a.toFixed(2)} to 1, released ${b.toFixed(2)}`, [mine[dark].line, mine[dark].card]); }
}
const LANGS = process.env.VB_LANGS?.split(",") || ["en", "de", "es", "fr", "it", "ja", "ko", "nl", "pl", "pt-BR", "zh-CN"];
/** Name, page, how the app answers, and what is pressed until the page is there. */
export const SCENES = [
  ["home", "login"], ["home, locked", "login", { locked: true }], ["home, not a site", null], ["home, two vaults", "login", { homes: [{ home: 1, colour: "teal", mark: "m1", active: true }, { home: 0, colour: "blue", mark: "m0", active: false }] }],
  ["login with a code", "login", {}, async (p) => { await p.pressed("get"); await p.wait("txt('code-text')"); }],
  ["password shown", "login", {}, async (p) => { await p.pressed("get"); await p.wait("txt('code-text')"); await p.press("d-pass-show"); }],
  ["login without a code", "plain", {}, async (p) => { await p.pressed("get"); await p.wait("txt('account-filled')"); }],
  ["code on another device", "far", {}, async (p) => { await p.pressed("get"); await p.wait("/Asked|\\S/.test(txt('account-status'))"); await sleep(300); }],
  ["no login", "none", {}, async (p) => { await p.pressed("get"); await p.wait("txt('status') || txt('account-status')"); }],
  ["two logins", "two", {}, async (p) => { await p.pressed("get"); await p.wait("vis('list-page')"); }],
  ["cards", "card:/pay", {}, async (p) => { await p.wait("vis('fill-card')", 3000); await p.press("fill-card"); await p.wait("txt('status') || txt('cards-status') || vis('cards-page')"); await sleep(200); }],
  ["found", "login", {}, async (p) => { await p.is("($('search').value = 'bank', $('search').dispatchEvent(new Event('input', { bubbles: true })), true)"); await p.press("search-go"); await p.wait("vis('found-one')"); }],
  ["found, two", "login", {}, async (p) => { await p.is("($('search').value = 'two', $('search').dispatchEvent(new Event('input', { bubbles: true })), true)"); await p.press("search-go"); await p.wait("vis('found-list')"); }],
  ["add", "login", {}, async (p) => { await p.press("add"); await p.wait("vis('add-page')"); await sleep(150); }],
  ["add, a made password", "login", {}, async (p) => { await p.press("add"); await p.wait("vis('add-page')"); await p.press("add-gen"); await p.wait("$('add-pass').value"); await p.press("reveal"); await sleep(200); }],
  ["edit", "login", {}, async (p) => { await p.pressed("get"); await p.wait("txt('code-text')"); await p.press("account-edit"); await p.wait("vis('edit-page')"); await sleep(150); }],
  ["a code by hand", "login", {}, async (p) => { await p.pressed("get"); await p.wait("txt('code-text')"); await p.press("account-edit"); await p.wait("vis('add-code')"); await p.press("add-code"); await p.wait("vis('code-page')"); await sleep(150); }],
  ["no app", "login", { mode: "die" }, async (p) => { await sleep(500); }],
];
// What is drawn: each element's box, words, letters and shape. Its colours apart.
const SHAPE = `(() => { const out = [], colours = {}; for (const e of document.querySelectorAll("body, body *")) { if (!e.getClientRects().length || e.closest("script, style")) continue; const r = e.getBoundingClientRect(), c = getComputedStyle(e);
  const own = [...e.childNodes].filter((n) => n.nodeType === 3).map((n) => n.data.trim()).join("|"), key = e.tagName + "#" + e.id;
  out.push([key, r.x, r.y, r.width, r.height, own, c.font, c.borderRadius, c.borderWidth, c.padding, c.opacity, c.textAlign, e.disabled ? "off" : "", e.placeholder || "", e.title || "", e.getAttribute("aria-label") || ""].join(" ; ")); }
  return { shape: out, wide: [...document.querySelectorAll("button, .bar b, p, label, small")].filter((e) => e.getClientRects().length && e.scrollWidth > e.clientWidth + 1 && getComputedStyle(e).display !== "inline").map((e) => (e.id || e.tagName) + ": " + e.textContent.trim()), h: document.documentElement.scrollHeight, lang: chrome.i18n.getUILanguage(), text: document.body.innerText }; })()`;
/** Meant to be other than released: the line with the key (Chromium keeps the released one for itself, so there it says none) is taken away in both and looked at alone;
 *  and while a code is on another device ours says Get where the released one says Fill, which would fill none (decision 91). */
const MEANT = { "code on another device": "Get for Fill" };
export default (c) => {
  const walk = async (b, A, name, scene, shot) => {
    const [title, at, conf = {}, go] = scene; A.set(name, { mode: "", locked: false, homes: null, state: "asking", ...conf });
    const [host, page] = (at || "").split(":"), t = await b.page(at ? c.S.at(host, page || (host === "plain" || host === "far" || host === "none" || host === "two" ? "/login" : "/login")) : "about:blank");
    const p = await b.popup(name, t, { ready: false }); await p.wait(READY, 3000); await sleep(120); if (go) await go(p);
    // The seconds of a code run: they are put to one number, and what moves stands still.
    await p.is(`(document.head.append(Object.assign(document.createElement("style"), { textContent: "* { animation: none !important; transition: none !important; caret-color: transparent !important }" })), true)`);
    await p.is(`(setInterval(() => {}, 1e9), (() => { for (let i = setInterval(() => {}, 1e9); i > 0; i--) clearInterval(i); })(), $('code-left').textContent = $('code-left').textContent.replace(/\\d+/, "20"), $('code-bar').style.width = "70%", document.activeElement?.blur(), true)`);
    // Words that are each one's own by design: the app that answers says who it is.
    await p.is(`((() => { const w = document.createTreeWalker(document.body, 4); while (w.nextNode()) { const n = w.currentNode; const x = n.data.replaceAll("released-user", "a-user").replaceAll("ours-user", "a-user").replaceAll("Pw-released-", "Pw-a-").replaceAll("Pw-ours-", "Pw-a-").replaceAll("released", "a").replaceAll("ours-", "a-").replace(/111 ?222|333 ?444/, "123 456"); if (x !== n.data) n.data = x; } for (const i of document.querySelectorAll("input")) i.value = i.value.replace(/released|ours/g, "a"); })(), true)`);
    const key = await p.is("txt('shortcut')"); await p.is("($('shortcut').remove(), true)");
    const got = { ...(await p.eval(SHAPE)), key }, pic = shot && !c.firefox ? Buffer.from((await p.send("Page.captureScreenshot", { format: "png" })).data, "base64") : null;
    return { p, t, got, pic, title };
  };
  return {
    look: async () => {
      const R = fs.readFileSync(`${c.clone}/extension/popup.html`, "utf8"); let screens = 0, meant = 0, same = 0, pictures = 0, equal = 0; const near = []; const wide = {}, english = {};
      const langs = c.firefox ? ["en"] : LANGS;
      for (const lang of langs) for (const dark of lang === "en" ? [false, true] : [false]) {
        // Ours once more with the released page's block of colours (the text of <style>) and icons: then the pictures have to be the same.
        const ext = [c.released(), c.ours({ edit: (m, to) => { if (c.broken) { const f = `${to}/popup.html`; fs.writeFileSync(f, fs.readFileSync(f, "utf8").replace("Search any site or app", "Search any site")); } } })];
        const pics = {}, shapes = {};
        if (lang === "en" && !dark) colours(c, fs.readFileSync(`${ext[1].dir}/popup.html`, "utf8"), R);
        for (const pass of ["ours", "recoloured", "released"]) {
          const x = pass === "released" ? ext[0] : ext[1];
          if (pass === "recoloured") { const f = `${x.dir}/popup.html`, h = fs.readFileSync(f, "utf8"), s = /<style>[\s\S]*?<\/style>/; fs.writeFileSync(f, h.replace(s, () => s.exec(R)[0])); fs.cpSync(`${ext[0].dir}/icons`, `${x.dir}/icons`, { recursive: true }); }
          const [b, A] = await c.start([x], { lang, args: dark ? ["--force-dark-mode", "--blink-settings=preferredColorScheme=0"] : [] });
          const who = x.name; for (const s of SCENES) { const g = await walk(b, A, who, s, true); (pics[pass] ||= {})[s[0]] = g.pic; (shapes[pass] ||= {})[s[0]] = g.got; await g.p.close(); await g.t.close(); }
          b.end(); await sleep(200);
        }
        for (const [s] of SCENES) {
          const a = shapes.released[s], o = shapes.ours[s]; screens++; const d = a.shape.map((x, i) => [x, o.shape[i]]).filter(([x, y]) => x !== y);
          if (MEANT[s]) { meant++; c.check(a.shape.some((x) => x.startsWith("BUTTON#account-fill")) && o.shape.some((x) => x.startsWith("BUTTON#account-get")), `${lang}, ${s}: ${MEANT[s]}`, d.slice(0, 3)); screens--; continue; }
          const ok = !d.length && a.shape.length === o.shape.length; if (ok) same++; else c.check(false, `${lang}${dark ? " dark" : ""}, ${s}: the same boxes and words`, d.slice(0, 2));
          if (pics.released[s]) { pictures++; if (pics.released[s].equals(pics.recoloured[s])) equal++; else { const k = off(pics.released[s], pics.recoloured[s]); if (k <= 150) near.push(k); else c.check(false, `${lang}${dark ? " dark" : ""}, ${s}: with the released colours the same picture`, `${k} pixels differ`); } }
          if (c.out && lang === "en") { fs.mkdirSync(c.out, { recursive: true }); for (const w of ["released", "ours", "recoloured"]) if (pics[w][s]) fs.writeFileSync(`${c.out}/${s.replace(/\W+/g, "-")}${dark ? "-dark" : ""}-${w}.png`, pics[w][s]); }
          if (o.wide.length) wide[`${lang}/${s}`] = o.wide; if (JSON.stringify(a.wide) !== JSON.stringify(o.wide)) c.check(false, `${lang}, ${s}: cut words as released`, [a.wide, o.wide]);
          if (lang !== "en") (english[lang] ||= new Set()), o.lang.toLowerCase().startsWith(lang.slice(0, 2)) || c.check(false, `${lang}: the browser speaks it`, o.lang);
        }
      }
      c.check(same === screens, `the same boxes, words and letters: ${same} of ${screens} screens (${SCENES.length} pages of the popup, ${langs.length} languages, light; English dark too)`);
      if (pictures) c.check(equal + near.length === pictures, `with the released page's style and icon in ours, the same picture byte for byte: ${equal} of ${pictures}; ${near.length} with ${Math.max(0, ...near)} pixels off at most, a letter's edge`);
      console.log(`     words wider than their box, in both alike: ${JSON.stringify(wide)}`);
    },
    reader: async () => {
      const got = {}; let things = 0, nameless = 0; const keys = {};
      for (const x of [c.released(), c.ours({ edit: (m, to) => { if (c.broken) { const f = `${to}/popup.html`; fs.writeFileSync(f, fs.readFileSync(f, "utf8").replaceAll('aria-label="Back"', "")); } } })]) {
        const [b, A] = await c.start([x]);
        for (const s of SCENES) { const g = await walk(b, A, x.name, s, false); await g.p.send("Accessibility.enable");
          const { nodes } = await g.p.send("Accessibility.getFullAXTree"), v = (y) => y?.value ?? "", props = (y) => (y.properties || []).filter((q) => ["disabled", "required", "readonly", "live", "checked", "pressed", "expanded", "level", "invalid"].includes(q.name)).map((q) => `${q.name}=${v(q.value)}`).join(",");
          const list = nodes.filter((y) => !y.ignored && !["none", "generic", "InlineTextBox", "LineBreak", "RootWebArea"].includes(v(y.role))).map((y) => `${v(y.role)} "${v(y.name)}" ${props(y)}`.trim());
          const focus = await g.p.is(`[...document.querySelectorAll("button, input, select, a[href], [tabindex]")].filter((e) => e.getClientRects().length && !e.disabled && e.tabIndex >= 0).map((e) => e.id || e.textContent.trim())`);
          (got[x.name] ||= {})[s[0]] = [...list, "keys: " + focus.join(" > ")];
          for (const y of nodes) if (!y.ignored && ["button", "textbox", "searchbox", "checkbox", "link", "slider", "combobox", "spinbutton"].includes(v(y.role))) { if (x.name === "ours") things++; if (!v(y.name).trim()) { if (x.name === "ours") { nameless++; c.check(false, `${s[0]}: a ${v(y.role)} with no name`, y.properties?.slice(0, 2)); } } }
          if (g.got.key) keys[x.name] = g.got.key; await g.p.close(); await g.t.close(); }
        b.end();
      }
      let same = 0; for (const [s] of SCENES) { const a = got.released[s], o = got.ours[s]; if (MEANT[s]) { c.check(a.some((x) => x.startsWith('button "Fill"')) && o.some((x) => x.startsWith('button "Get')), `${s}: ${MEANT[s]}`, [a, o]); continue; } if (JSON.stringify(a) === JSON.stringify(o)) same++; else c.check(false, `${s}: the same for a screen reader`, a.map((x, i) => [x, o[i]]).find(([x, y]) => x !== y)); }
      const N = SCENES.length - Object.keys(MEANT).length; c.check(same === N, `a screen reader is given the same as by the released popup: ${same} of ${N} pages`); console.log(`     the line with the key: ${JSON.stringify(keys)}`); c.check(!nameless, `each thing to press or type in has a name: ${things - nameless} of ${things}`);
      if (c.out) fs.mkdirSync(c.out, { recursive: true }), fs.writeFileSync(`${c.out}/reader.json`, JSON.stringify(got.ours, null, 1));
    },
  };
};

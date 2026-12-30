// run.mjs V269 EXTENSION      our extension's service worker under the released 26.9's own unit checks (flows/drivers/extension.mjs of a clone at v26.9), unchanged but
// that their stand-in popup says which site it shows, as the popup does with every message. Then a page that goes elsewhere while the popup is open, and two vaults.
import { spawnSync } from "node:child_process";
import fs from "node:fs";
import path from "node:path";
const [released, extension] = process.argv.slice(2).map((x) => path.resolve(x));
const from = path.join(released, "flows/drivers/extension.mjs");
let t = fs.readFileSync(from, "utf8");
const once = (was, now) => { if (t.split(was).length !== 2) throw new Error(`extension.mjs is not as expected: ${was.slice(0, 60)}`); t = t.replace(was, () => now); };
once('w.popup = (msg) => send(msg, { url: POPUP });', `const shown = new URL(tabUrl).protocol === "https:" ? new URL(tabUrl).hostname : null;
  w.popup = (msg) => send({ on: shown, ...msg }, { url: POPUP });`);
once("  async page_cannot_ask() {", `  async also_page_went_elsewhere() {
    const card = { number: "4111111111111111", expiry: "12/30", cvv: "123" };
    const went = async (msg, first) => {
      const w = world({ app: one });
      if (first) await w.popup(first);
      w.tab.url = "https://evil.example/";
      return { w, r: await w.popup(msg) };
    };
    const a = await went({ type: "fill-card", card }, { type: "cards" }), b = await went({ type: "fill-found", username: "ana", password: "p", site: "other.example" }), c = await went({ type: "cards" });
    check(!a.r.ok && !b.r.ok && !c.r.ok && !b.w.native.some((m) => m.type === "used") && !c.w.native.some((m) => m.type === "cards"), "also: a card or a found login is not for the page that took the place of the one shown");
    const d = await went({ type: "save", username: "ana", password: "typed-1", fillPage: true }), e = await went({ type: "edit", username: "ana", password: "pw-2", current: "pw-1", fillPage: true });
    check([d, e].every((x) => !x.r.filledNew && x.w.native.find((m) => m.type === "save" || m.type === "edit")?.host === "shop.example"), "also: a save and an edit are for the site shown, and nothing goes into the page now there");
  },
  async also_two_vaults() {
    const homes = (front) => [{ home: 0, colour: "gold", mark: "m0", active: front === "m0" }, { home: 1, colour: "teal", mark: "m1", active: front === "m1" }].sort((x, y) => y.active - x.active);
    let front = "m0";
    const app = { status: () => ({ ok: true, locked: true, homes: homes(front) }), query: () => ({ ok: true, credentials: [{ username: "ana", password: "pw-1", mark: front }] }),
      used: (m) => (m.mark === front ? { ok: true } : { ok: false, error: "gone" }), front: (m) => { front = m.mark; return { ok: true, locked: true, homes: homes(front) }; } };
    const w = world({ app });
    await w.popup({ type: "fill" });
    check(w.native.find((m) => m.type === "used")?.mark === "m0", "also: what is asked about a login names the vault that gave it");
    const s = await w.popup({ type: "state" });
    check(s.vaults?.length === 2 && s.vaults[0].mark === "m0" && s.last?.username === "ana", "also: the popup has both vaults, the one in front first, and the login filled last");
    const f = await w.popup({ type: "front", mark: "m1" });
    check(f.ok && f.vaults[0].mark === "m1" && !(await w.popup({ type: "state" })).last, "also: the other vault in front, and nothing left of the first one's login");
  },
  async page_cannot_ask() {`);
// With the rules in Blood (blood/ext/boxes) the page functions have other names, and one fill is two of them. These checks script a page function's answer and look at the
// worker round it: so the four that fill answer as the released ones do. The rules for hosts are the real ones.
if (fs.existsSync(path.join(extension, "boxes.wasm"))) {
  once('"background.js"), "utf8");', `"background.js"), "utf8") + [["loginIn", "fillInPage"], ["cardIn", "cardInPage"], ["changeIn", "fillChangeInPage"], ["stepIn", "stepProbe"]]
    .map(([ours, theirs]) => \`\\n\${ours} = (target, args) => chrome.scripting.executeScript({ target, func: function \${theirs}() {}, args });\`).join("");`);
  once("vm.runInContext(source,", 'vm.runInContext(source.replace(/const (loginIn|cardIn|changeIn|stepIn) = /g, "let $1 = "),');
  once("    chrome, URL,", '    fetch: async () => new Response(fs.readFileSync(path.join(extDir, "boxes.wasm")), { headers: { "content-type": "application/wasm" } }), WebAssembly, TextDecoder,\n    chrome, URL,');
}
const at = path.join(released, "flows/drivers", `.vb-${process.pid}.mjs`);
fs.writeFileSync(at, t);
const r = spawnSync("node", [at], { env: { ...process.env, VULTI_EXTENSION_DIR: extension }, encoding: "utf8" });
fs.unlinkSync(at);
const good = (r.stdout.match(/^  ok  /gm) || []).length, bad = r.stdout.match(/^  FAIL .*$/gm) || [];
for (const l of bad) console.log(l);
console.log(`${good} of ${good + bad.length} checks${r.stderr ? "\n" + r.stderr.slice(0, 500) : ""}`);
process.exit(r.status || (good < 60 ? 1 : 0));

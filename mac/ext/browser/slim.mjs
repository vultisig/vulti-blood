// The browser extension's files without what no browser reads: comments, and blanks at the ends of lines and between signs. Nothing is renamed or
// rewritten, so a line of the result is a line of the source. The scripts are cut by the parser that is inside Node (acorn), and each is parsed again:
// its tree must be the source's, or nothing is written.
//   node --expose-internals slim.mjs EXTENSION TO        TO must not be there
import { createRequire } from "node:module";
import fs from "node:fs";
import path from "node:path";

const acorn = createRequire(import.meta.url)("internal/deps/acorn/acorn/dist/acorn");
const [src, to] = process.argv.slice(2);
if (!src || !to || fs.existsSync(to)) { console.error("slim: EXTENSION TO, and TO must not be there"); process.exit(2); }

const how = { ecmaVersion: "latest", sourceType: "script" };
const tree = (s) => JSON.stringify(acorn.parse(s, how), (k, v) => (k === "start" || k === "end" ? undefined : typeof v === "bigint" ? `${v}n` : v instanceof RegExp ? String(v) : v));

function script(s, name) {
  const all = [];
  acorn.parse(s, { ...how, onToken: all });
  let out = "", at = 0;
  for (const t of all) {
    const gap = s.slice(at, t.start), a = out.at(-1) ?? "", b = s[t.start] ?? "";
    // Inside a template every blank is text.
    if (t.type.label === "template" || t.type.label === "`" && !/^\s/.test(gap)) out += gap;
    else if (out && gap.includes("\n")) out += "\n";
    else if (out && gap && (/[\w$#\\]/.test(a) && /[\w$#\\]/.test(b) || a === "+" && b === "+" || a === "-" && b === "-" || a === "/" || b === "/")) out += " ";
    out += s.slice(t.start, t.end);
    at = t.end;
  }
  out += "\n";
  if (tree(out) !== tree(s)) throw new Error(`${name}: the short one is another program`);
  return out;
}

// Whole lines alone: a blank inside one may be seen on the page.
const page = (s) => s.replace(/<!--[^]*?-->/g, "").replace(/<style>[^]*?<\/style>/g, (x) => x.replace(/\/\*[^]*?\*\//g, "")).split("\n").map((l) => l.trim()).filter(Boolean).join("\n") + "\n";

const files = fs.readdirSync(src, { recursive: true, withFileTypes: true }).filter((f) => f.isFile() && f.name !== ".DS_Store").map((f) => path.relative(src, path.join(f.parentPath, f.name)));
const made = files.map((f) => {
  const b = fs.readFileSync(path.join(src, f));
  if (f.endsWith(".js")) return [f, script(b.toString(), f), b.length];
  if (f.endsWith(".json")) return [f, JSON.stringify(JSON.parse(b.toString())) + "\n", b.length];
  if (f.endsWith(".html")) { if (/<(pre|textarea|script(?! src))/.test(b.toString())) throw new Error(`${f}: has a part whose blanks count`); return [f, page(b.toString()), b.length]; }
  return [f, b, b.length];
});
let was = 0, now = 0;
for (const [f, b, n] of made) { fs.mkdirSync(path.dirname(path.join(to, f)), { recursive: true }); fs.writeFileSync(path.join(to, f), b); was += n; now += Buffer.byteLength(b); }
console.log(`slim: ${files.length} files, ${was} bytes before, ${now} after`);

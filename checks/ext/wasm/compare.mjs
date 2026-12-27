// compare.mjs EXTENSION sites.wasm      the extension's rules on hosts, as its own JavaScript has them and as Blood in WebAssembly: the same answers, how long, how big.
import fs from "node:fs";
import zlib from "node:zlib";
const [ext, module] = process.argv.slice(2);
const lines = fs.readFileSync(`${ext}/background.js`, "utf8").split("\n");
const code = ["const lastTwo", "const mayShareSite", "const SHARED_SITES", "const sharedSite"].map((n) => lines.find((l) => l.startsWith(n))).join("\n");
const js = new Function(`${code}; return { near: mayShareSite, shared: sharedSite }`)();
const wasm = fs.readFileSync(module);
const start = performance.now();
const b = (await WebAssembly.instantiate(wasm, {})).instance.exports;
const started = performance.now() - start;
const room = b.blood_alloc(1024, 8), text = new TextEncoder();
const put = (s, at) => text.encodeInto(s, new Uint8Array(b.memory.buffer, room + at, 512)).written;
const ours = { near: (x, y) => b.vs_may_share(room, put(x, 0), room + 512, put(y, 512)) === 1, shared: (x) => b.vs_shared(room, put(x, 0)) === 1 };

const names = ["a", "www", "x-y", "shop", "github", "myshopify", "co", "test1"], ends = ["com", "io", "co.uk", "github.io", "gob.mx", "myshopify.com", "fly.dev", "web.app", "example.com", ""];
let seed = 7;
const pick = (n) => (seed = (Math.imul(seed, 1103515245) + 12345) >>> 0) % n;
const host = () => { const h = []; for (let k = pick(3); k >= 0; k--) h.push(names[pick(8)]); h.push(ends[pick(10)]); return h.filter(Boolean).join(".") + (pick(8) === 0 ? "." : ""); };
const pairs = Array.from({ length: 200000 }, () => [host(), host()]);
let other = 0, yes = 0;
for (const [x, y] of pairs) { const n = js.near(x, y), s = js.shared(x); yes += n || s; other += n !== ours.near(x, y) || s !== ours.shared(x); }
const time = (f) => { let best = Infinity; for (let q = 0; q < 9; q++) { const t = performance.now(); let n = 0; for (const [x, y] of pairs) n += f(x, y); best = Math.min(best, performance.now() - t); } return Math.round((best * 1e6) / pairs.length); };
console.log(`${pairs.length} pairs of hosts, ${yes} with a yes in them: ${other} different`);
console.log(`one site or two: ${time(js.near)} ns in JavaScript, ${time(ours.near)} in WebAssembly; a site shared by many: ${time((x) => js.shared(x))} and ${time((x) => ours.shared(x))}; ${started.toFixed(1)} ms to start the module`);
console.log(`bytes: ${code.length} and ${wasm.length}; compressed ${zlib.gzipSync(code).length} and ${zlib.gzipSync(wasm).length}`);
process.exit(other ? 1 : 0);

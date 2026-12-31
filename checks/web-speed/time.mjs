// One P-384 key exchange in wasm, the Rust's crate beside ours, in turns; node's own OpenSSL says whether each answer is right. Run by run.sh.
import fs from "node:fs"; import crypto from "node:crypto";
const e = crypto.createECDH("secp384r1"); e.generateKeys(); const f = crypto.createECDH("secp384r1"); f.generateKeys();
const d = Buffer.alloc(48); e.getPrivateKey().copy(d, 48 - e.getPrivateKey().length); const q = f.getPublicKey(), want = e.computeSecret(q).toString("hex"), N = 200, S = process.argv[2];
const got = {};
async function load(file) { const m = new WebAssembly.Module(fs.readFileSync(file)), im = {}; for (const i of WebAssembly.Module.imports(m)) (im[i.module] ||= {})[i.name] = i.kind === "function" ? () => 0 : undefined; return new WebAssembly.Instance(m, im).exports; }
const r = await load(S + "/rust.wasm");
new Uint8Array(r.memory.buffer).set(d, r.room()); new Uint8Array(r.memory.buffer).set(q, r.room() + 48);
const runs = { "Rust, opt 3": () => { const c = r.ecdh(N); if (c) throw Error("rust " + c); return Buffer.from(r.memory.buffer, r.made(), 48).toString("hex"); } };
for (const o of ["z", "3"]) { const b = await load(`${S}/b${o}.wasm`), at = Number(b.blood_alloc(4096, 8));
  new Uint8Array(b.memory.buffer).set(d, at); new Uint8Array(b.memory.buffer).set(q, at + 48);
  const call = () => { for (const t of [(x) => x, BigInt]) try { return b.vq_ecdh(at, t(48), at + 48, t(97), at + 200, t(48)); } catch (x) { if (t === BigInt) throw x; } };
  runs[`Blood, opt ${o}`] = () => { for (let i = 0; i < N; i++) { const c = call(); if (Number(c) !== 48) throw Error("blood " + c); } return Buffer.from(b.memory.buffer, at + 200, 48).toString("hex"); }; }
for (let k = 0; k < 9; k++) for (const [n, run] of Object.entries(runs)) { const t = performance.now(), h = run(); (got[n] ||= []).push((performance.now() - t) / N); if (h !== want) throw Error(n + ": wrong"); }
for (const [n, v] of Object.entries(got)) { v.sort((a, b) => a - b); console.log(`${n}: median ${v[4].toFixed(3)} ms, best ${v[0].toFixed(3)}, worst ${v[8].toFixed(3)} for one key exchange; the answer is node's`); }

// The library built for wasm32, called over the cases that vulti-ffi answered: mac/blood-ffi/test.c again, with 32-bit pointers in Blood's own part.
//
//   node cases.mjs core.wasm vb_mac.h < cases
//
// Every rule is test.c's: the answer's bytes, the random bytes taken, one byte too little, and a damaged argument that must not trap. A trap ends a
// wasm program for good, so the first one ends this too. Prints no input and no answer: they stand for secrets.
import { readFileSync, readSync } from "node:fs";
const [file, header] = process.argv.slice(2), ROOM = 1 << 26, TOO_SMALL = -2, NONE = -1;
const FN = new Map();
for (const [, name, args] of readFileSync(header, "utf8").matchAll(/int32_t vb_mac_(\w+)\(([^;]*?)\);/g)) {
    const parts = args.split(",").map((s) => s.trim()).slice(0, -2), shape = [];
    for (let i = 0; i < parts.length; ) if (parts[i].includes("*")) { shape.push("slice"); i += 2; } else { shape.push("number"); i++; }
    FN.set(name, { name, shape, cases: 0, wrong: 0, small: 0, none: 0, damaged: 0, upset: 0 });
}
let given = Buffer.alloc(0), asked = 0, over = 0, mem = () => new Uint8Array(core.memory.buffer);
const float = Math.fround, env = {
    getentropy(to, n) {
        to >>>= 0; n = Number(n); const k = Math.min(n, given.length); if (k < n) over++;
        const m = mem(); m.set(given.subarray(0, k), to); m.fill(over > 1 ? 0x5a : 0xff, to + k, to + n); given = given.subarray(k); asked++; return 0;
    },
    sin: Math.sin, cos: Math.cos, exp: Math.exp, pow: Math.pow, expf: (x) => float(Math.exp(x)), cosf: (x) => float(Math.cos(x)), logf: (x) => float(Math.log(x)), powf: (x, y) => float(x ** y), hypotf: (x, y) => float(Math.hypot(x, y)),
};
const core = new WebAssembly.Instance(new WebAssembly.Module(readFileSync(file)), { env }).exports;
core.__wasm_call_ctors?.();
const room = (n) => { const p = core.blood_alloc(n, 1) >>> 0; if (!p) { console.log("no room for the test"); process.exit(2); } return p; };
const OUT = room(ROOM), COPY = room(1 << 20); let IN = room(1 << 20), inRoom = 1 << 20;

const held = Buffer.alloc(1 << 22); let from = 0, to = 0;
function read(n) {
    const out = Buffer.alloc(n); let at = 0;
    while (at < n) {
        if (from === to) { from = 0; try { to = readSync(0, held, 0, held.length); } catch (e) { if (e.code === "EAGAIN") { to = 0; continue; } if (e.code !== "EOF") throw e; to = 0; } if (!to) return at ? null : undefined; }
        const k = Math.min(n - at, to - from); held.copy(out, at, from, from + k); from += k; at += k;
    }
    return out;
}
const objects = new Array(256).fill(0n), MARK = 0x0B1EC70B1EC70Bn, NEW = 0x0B1EC70B1EC70Cn, place = (v) => v >> 8n === MARK;
/** Where the arguments lie: at any address, not only a round one. */
function lay(slices) {
    const all = slices.reduce((n, s) => n + s.length + 1, 0); if (all > inRoom) { core.blood_free?.(IN, inRoom); inRoom = all * 2; IN = room(inRoom); }
    const m = mem(); let p = IN; return slices.map((s) => { m.set(s, p); const at = p; p += s.length + 1; return at; });
}
let now = "";
function call(f, at, len, x, out, cap) {
    const args = []; let i = 0, j = 0; for (const s of f.shape) if (s === "slice") { args.push(at[i], len[i]); i++; } else args.push(BigInt.asIntN(64, x[j++]));
    now = f.name; return core["vb_mac_" + f.name](...args, out, cap);
}
const same = (p, want, a, b) => Buffer.compare(Buffer.from(core.memory.buffer, p + a, b - a), want.subarray(a, b)) === 0;
const number = (p) => new DataView(core.memory.buffer).getBigUint64(p, true);
function made(a, n) {
    let k = 0; if (n < 9 || a[0]) return [0, 1];
    while (k < 8 && 9 + 8 * k <= n && place(a.readBigUInt64LE(1 + 8 * k))) k++; if (k) return [k, 1];
    while (k < 8 && 9 + 8 * k <= n && place(a.readBigUInt64LE(n - 8 * (k + 1)))) k++; return [k, n - 8 * k];
}
let turn = 12345, whole = false, most = 0;
try {
    for (let head; (head = read(4)); ) {
        const len = head.readUInt32LE(); if (!len) { whole = true; break; }
        const c = read(len); let p = 0; const u8 = () => c[p++], u32 = () => (p += 4, c.readUInt32LE(p - 4)), take = (n) => (p += n, c.subarray(p - n, p));
        let l = u8(); const once = l >> 7; l &= 127; const f = FN.get(take(l).toString()); if (!f) { console.log("no such function"); process.exit(2); }
        const a = [...Array(u8())].map(() => take(u32())), n = a.map((s) => s.length), x = [...Array(u8())].map(() => { p += 8; const v = c.readBigUInt64LE(p - 8); return place(v) ? objects[Number(v & 255n)] : v; });
        const random = take(u32()), want = (p += 4, c.readInt32LE(p - 4)), r = want >= 0 ? take(want) : null, reconcile = f.name === "unlocked_vault_reconcile";
        f.cases++; let at = lay(a), early = false; const begin = () => { given = random; asked = over = 0; };
        const short = () => {
            const show = Math.min(want - 1, 64); mem().fill(0xa5, COPY, COPY + 64); begin(); const s = call(f, at, n, x, COPY, want - 1), m = mem(); let bad = s !== TOO_SMALL || asked > 0; f.small++;
            for (let i = 0; i < show; i++) bad ||= m[COPY + i] !== 0xa5; return bad;
        };
        if (want > 0 && reconcile) early = short();
        begin(); const got = call(f, at, n, x, OUT, ROOM), list = reconcile && want > 9 && !r[0], [makes, start] = list || !(want > 0) ? [0, 1] : made(r, want);
        let bad = got !== want || (want > 0 && (!same(OUT, r, 0, list ? want - 8 : makes ? start : want) || (makes > 0 && !same(OUT, r, start + 8 * makes, want))));
        if (list && !bad) { const w = r.readBigUInt64LE(want - 8), g = number(OUT + want - 8); if (place(w)) bad = g !== objects[Number(w & 255n)]; else { bad = w >> 8n !== NEW || !g || objects.includes(g); if (!bad) objects[Number(w & 255n)] = g; } }
        for (let i = 0; i < makes && !bad; i++) { const g = number(OUT + start + 8 * i); objects[r[start + 8 * i]] = g; bad = !g; }
        bad ||= given.length !== 0 || (over > 0 && f.name !== "generate_password") || asked > 0 !== random.length > 0 || early;
        if (want < 0) f.none++;
        turn = (Math.imul(turn, 1103515245) + 12345) >>> 0;
        if (want > 0 && (turn >>> 16) & 1 && !reconcile && want <= 1 << 20) bad = short() || bad;
        if (bad) f.wrong++;
        const w = a.length ? (turn >>> 21) % a.length : 0;
        if (a.length && !once && n[w] > 0 && n[w] <= 1 << 20 && !((turn >>> 17) & 3)) {
            const hurt = Buffer.from(a[w]), k = (turn >>> 5) % n[w]; if ((turn >>> 19) & 1) a[w] = hurt.subarray(0, k); else { hurt[k] ^= 1 + ((turn >>> 9) & 254); a[w] = hurt; }
            at = lay(a); begin(); const m = a.map((s) => s.length), s = call(f, at, m, x, OUT, ROOM); f.damaged++;
            if (makes && s >= 1 + 8 * makes && !mem()[OUT]) for (let i = 0; i < makes; i++) { const h = number(OUT + (start === 1 ? 1 : s - (want - start)) + 8 * i); if (core.vb_mac_object_end(h, COPY, 1) !== 1) f.wrong++; }
            if (!(s > 0 || s === NONE || (s === -3 && want === -3))) f.upset++;
        }
        most = Math.max(most, core.memory.buffer.byteLength);
    }
} catch (e) { if (!(e instanceof WebAssembly.RuntimeError)) throw e; console.log(`TRAPPED in ${now}: ${e.message}`); console.log((e.stack || "").split("\n").slice(1, 8).join("\n")); process.exit(1); }
if (!whole) { console.log("THE CASES STOP SHORT: no result"); process.exit(1); }
const pad = (s) => String(s).padStart(9); let all = 0, bad = 0, hurt = 0; console.log("function".padEnd(28) + " " + ["cases", "none", "too small", "damaged", "TRAPPED", "WRONG"].map(pad).join(" "));
for (const f of FN.values()) if (f.cases) { console.log(f.name.padEnd(28) + " " + [f.cases, f.none, f.small, f.damaged, f.upset, f.wrong].map(pad).join(" ")); all += f.cases; bad += f.wrong + f.upset; hurt += f.damaged; }
console.log(`${all} cases, ${hurt} damaged arguments, 0 traps, ${bad} wrong; memory ${most >> 20} MiB, ${(ROOM >> 20)} of it the test's`); process.exit(bad ? 1 : 0);

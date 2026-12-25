"""Small functions that each leak a secret by a roundabout path; the check should refuse them all.
Run in an empty folder with B=<blood-dev> and BLOOD_STD_STORE, BLOOD_CACHE_DIR set."""
import subprocess,sys,re,os
B=os.environ['B']
open('package.blood','w').write('Package { name: "probe", version: "0.1.0" }\n')
P='''namespace probe
struct Pt { a: u64, b: u64 }
struct Box { v: [u64; 4] }
@constant_time @overflow(wrap) fn Box.put(mut b: Box, x: u64) { b.v[0] = x }
@constant_time fn Box.get(b: Box, x: u64) -> u64 { b.v[0] ^ x }
@constant_time fn id(x: u64) -> u64 { x }
@constant_time(public: [i]) fn row(t: [u64], i: u64) -> [u64] from { t } { t[i..t.len()] }
struct Bad { code: u64 }
@constant_time fn may(x: u64) -> u64 fails { Bad } { x }
@constant_time fn swap2(mut a: [u64; 2], mut b: [u64; 2]) { let t = a[0]; a[0] = b[0]; b[0] = t }
@constant_time fn mint() -> u64 { std.crypto.classify(7u64) }
enum Two { A { x: u64 }, B }
'''
T={
"method writes self": "fn f(k: u64) -> u64 { let b = Box { v: [0; 4] }; b.put(k); if b.v[1] == 0 { 1 } else { 2 } }",
"method result": "fn f(k: u64) -> u64 { let b = Box { v: [0; 4] }; if b.get(k) == 0 { 1 } else { 2 } }",
"loop carried": "@overflow(wrap) fn f(k: u64) -> u64 { let a: u64 = 0; let b: u64 = 0; for i in 0..4u64 { if b == 3 { return 1 }; b = a; a = k }; 0 }",
"loop accumulator": "fn f(k: u64) -> u64 { let r = loop (x: u64 = k) { break x }; if r == 0 { 1 } else { 2 } }",
"block value": "fn f(k: u64) -> u64 { let r = { let q = k; q }; if r == 0 { 1 } else { 2 } }",
"swap of two locals": "fn f(k: u64) -> u64 { let a: [u64; 2] = [k, 0]; let b: [u64; 2] = [0, 0]; swap2(mut a, mut b); if b[0] == 0 { 1 } else { 2 } }",
"for over secret slice": "fn f(k: [u64]) -> u64 { let n: u64 = 0; for x in k { if x == 0 { n = 1 } }; n }",
"struct spread": "fn f(k: u64) -> u64 { let p = Pt { a: 1, b: k }; let q = Pt { a: 2, ..p }; if q.b == 0 { 1 } else { 2 } }",
"tuple return": "fn f(k: u64) -> u64 { let t = (k, 1u64); let (x, y) = t; if x == y { 1 } else { 2 } }",
"enum payload": "fn f(k: u64) -> u64 { let e = Two.A { x: k }; match e { .A { x } => if x == 0 { 1 } else { 2 }, .B => 3 } }",
"option payload": "fn f(k: u64) -> u64 { let e: Option<u64> = .Some(k); if e is .Some(v) { if v == 0 { 1 } else { 2 } } else { 3 } }",
"caught result": "fn f(k: u64) -> u64 { let r = try { may(k)? } catch { Bad { code } => code }; if r == 0 { 1 } else { 2 } }",
"sub-slice returned by a callee": "fn f(k: [u64; 4]) -> u64 { let s = row(k, 1); if s[0] == 0 { 1 } else { 2 } }",
"vec push": "fn f(k: u64) -> u64 { let v: Vec<u64> = []; v.push(k); if v[0] == 0 { 1 } else { 2 } }",
"vec of secrets indexed": "fn f(k: u64) -> u64 { let v: Vec<u64> = [0, 1, 2, 3]; v[k & 3] }",
"hash then branch": "fn f(k: [u8; 32]) -> u64 { let h = std.crypto.Sha256.new(); h.update(k); let o: [u8; 32] = [0; 32]; h.finish_into_wipe(mut o); if o[0] == 0 { 1 } else { 2 } }",
"mask to bool": "fn f(k: u64) -> u64 { let b = k == 0; while b { return 1 }; 2 }",
"shift count unwrapped": "fn f(k: u64) -> u64 { 1u64 << k }",
"compound assign": "fn f(k: u64) -> u64 { let x: u64 = 1; x += k; x }",
"copy_bytes": "fn f(k: [u8; 4]) -> u64 { let t: [u8; 4] = [0; 4]; let _ = std.slice.copy_bytes(mut t, k); if t[1] == 0 { 1 } else { 2 } }",
"array equality": "fn f(k: [u8; 4], j: [u8; 4]) -> bool { k == j }",
"min": "fn f(k: u64) -> u64 { std.num.min(k, 5u64) }",
"string interpolation": "fn f(k: u64) -> str { \"$k\" }",
"early return through and": "@overflow(wrap) fn f(k: u64) -> bool { let r = k == 0 || k == 1; r }",
"defer reads": "fn f(k: u64) -> u64 { let t: [u64; 4] = [0; 4]; defer { let _ = t[k & 3] }; 1 }",
"const table by field": "fn f(k: Pt) -> u64 { let t: [u64; 4] = [1, 2, 3, 4]; t[k.a & 3] }",
"secret minted by a callee (documented gap)": "fn f(k: u64) -> u64 { let m = mint(); if m == 0 { 1 } else { 2 } }",
}
miss=0
for n,src in T.items():
    open('lib.blood','w').write(P+"@constant_time "+src+"\n")
    r=subprocess.run([B,"check","."],capture_output=True,text=True); t=r.stdout+r.stderr
    m=re.search(r"rejected (\w+): (.{0,110})",t)
    v="ACCEPTED (missed)" if r.returncode==0 else (("refused" if m and m.group(1)=="secret_flow" else "OTHER"))
    miss+= v!="refused"
    print(f"{v:18} {n}: {m.group(2) if m else t[:200] if r.returncode else ''}")
print("not refused:",miss,"of",len(T))

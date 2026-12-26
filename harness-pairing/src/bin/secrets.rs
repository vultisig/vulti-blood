//! EXPERIMENT (reports/crypto/pairing.md), Linux x86-64 only: what the
//! compiled code does with a handshake's secrets, of Blood and of the Rust.
//! Nothing printed is a secret: names, counts and lengths only.
//!
//!   secrets taint <blood|rust> <new|respond|finish|complete|seal|open|to_qr|from_qr>
//!       Under valgrind (tools/taint.py). The secrets are marked as undefined
//!       memory; memcheck reports every branch on them and every address made
//!       from them.
//!   secrets residue
//!       A child process does one side of a handshake, wipes the buffers it
//!       was given or got, and stops; its parent looks for the secrets in all
//!       its writable memory. `none` is a child that only takes the device's
//!       keys out of what it was given, `kept` one that does not wipe what it was given.

use std::io::{Read, Write};
use vpr_pairing::*;

/// A client request to valgrind; nothing outside it.
#[cfg(target_arch = "x86_64")]
fn request(what: u64, p: *const u8, n: usize) {
    let args: [u64; 6] = [what, p as u64, n as u64, 0, 0, 0];
    unsafe {
        std::arch::asm!(
            "rol rdi, 3", "rol rdi, 13", "rol rdi, 61", "rol rdi, 51", "xchg rbx, rbx",
            in("rax") args.as_ptr(), inout("rdx") 0u64 => _, inout("rdi") 0u64 => _,
        );
    }
}
#[cfg(not(target_arch = "x86_64"))]
fn request(_: u64, _: *const u8, _: usize) {
    panic!("only written for x86-64");
}
fn secret(b: &[u8]) {
    request(0x4d43_0001, b.as_ptr(), b.len());
}
fn public<T: ?Sized>(b: &T) {
    request(0x4d43_0002, (b as *const T).cast(), size_of_val(b));
}

struct Case {
    a: Who,
    b: Who,
    r1: Vec<u8>,
    r2: Vec<u8>,
    r3: Vec<u8>,
}

fn case(seed: u64) -> Case {
    let mut r = Rng::new(seed);
    let (a, b) = (Who::new(&mut r), Who::new(&mut r));
    let mut draw = |n: usize| {
        let mut v = r.bytes(n);
        v[0] &= 0x7f;
        v
    };
    Case { a, b, r1: draw(80), r2: draw(48 + 64 + 32), r3: draw(64) }
}

const NONE: [u8; 1] = [0];

fn taint(side: &str, op: &str) {
    let c = std::hint::black_box(case(1));
    let blood = side == "blood";
    // Everything public, made before anything is marked.
    let mut init = blood::new(1, &c.a, &c.r1).0.unwrap();
    let offer = init[..OFFER].to_vec();
    let (response, mut wait) = two(&blood::respond(&offer, &c.b, &NONE, &c.r2).0.unwrap());
    let (finish, mut sa) = two(&blood::finish(&init, &c.a, &response, &NONE, &c.r3).0.unwrap());
    let (ri, rr) = (rust::new(1, &c.a, &c.r1).0.unwrap(), rust::respond(&offer, &c.b, &NONE, &c.r2).0.unwrap().1);
    let mut rs = rust::finish(rust::new(1, &c.a, &c.r1).0.unwrap(), &c.a, &response, &NONE, &c.r3).0.unwrap().1;
    let sealed = rust::seal(&mut rust::complete(rust::respond(&offer, &c.b, &NONE, &c.r2).0.unwrap().1, &finish).unwrap(), &[9; 200]).unwrap();
    let plain = vec![9u8; 200];
    let code = match op {
        "new" => {
            // The session id among the random bytes is public.
            secret(&c.r1[..48]);
            secret(&c.r1[64..]);
            if blood { let r = blood::new(1, &c.a, &c.r1); public(&r); r.0.map(|_| ()) } else { let r = rust::new(1, &c.a, &c.r1); public(&r); std::mem::forget(r); Ok(()) }
        }
        "respond" => {
            // Not the ML-DSA signature's randomness, nor the key: see mldsa.md.
            secret(&c.r2[..112]);
            secret(&offer[100..]);
            if blood { let r = blood::respond(&offer, &c.b, &NONE, &c.r2); public(&r); r.0.map(|_| ()) } else { let r = rust::respond(&offer, &c.b, &NONE, &c.r2); public(&r); std::mem::forget(r); Ok(()) }
        }
        "finish" => {
            secret(&c.r3[..32]);
            if blood {
                secret(&init[100..]);
                let r = blood::finish(&init, &c.a, &response, &NONE, &c.r3);
                public(&r);
                r.0.map(|_| ())
            } else {
                // Its own scalar and secret, made of marked bytes; the ones
                // it was made with before are the same.
                std::mem::drop(ri);
                secret(&c.r1[..48]);
                secret(&c.r1[64..]);
                let i = rust::new(1, &c.a, &c.r1);
                public(&i.1);
                let i = i.0.ok().unwrap();
                let r = rust::finish(i, &c.a, &response, &NONE, &c.r3);
                public(&r);
                let ok = r.0.is_ok();
                std::mem::forget(r);
                if ok { Ok(()) } else { Err(0) }
            }
        }
        "complete" => {
            if blood {
                secret(&wait[100..116]);
                secret(&wait[148..260]);
                let r = blood::complete(&wait, &finish);
                public(&r);
                r.map(|_| ())
            } else {
                // Marked where it lies: the whole state but what is public
                // cannot be told apart from outside, so its secrets are
                // marked by making it from marked random bytes.
                std::mem::drop(rr);
                secret(&c.r2[..112]);
                let w = rust::respond(&offer, &c.b, &NONE, &c.r2).0.ok().unwrap().1;
                let r = rust::complete(w, &finish);
                public(&r);
                let ok = r.is_ok();
                std::mem::forget(r);
                if ok { Ok(()) } else { Err(0) }
            }
        }
        "seal" | "open" => {
            secret(&plain);
            if blood {
                secret(&sa[SESSION - 80..SESSION - 48]);
                secret(&sa[SESSION - 40..SESSION - 8]);
                let r = if op == "seal" { blood::seal(&mut sa, &plain) } else { blood::open(&mut sa, &sealed) };
                public(&r);
                r.map(|_| ())
            } else {
                let r = if op == "seal" { rust::seal(&mut rs, &plain) } else { rust::open(&mut rs, &sealed) };
                public(&r);
                r.map(|_| ())
            }
        }
        "to_qr" | "from_qr" => {
            let n = if op == "to_qr" { 3 } else { 2 };
            let of = if n == 3 { offer.clone() } else { blood::offer(3, &offer).unwrap() };
            // The secret is the last 16 bytes, or 32 digits.
            secret(&of[of.len() - if n == 3 { 16 } else { 32 }..]);
            let r = if blood { blood::offer(n, &of) } else { rust::offer(n, &of) };
            public(&r);
            r.map(|_| ())
        }
        _ => panic!("no operation {op}"),
    };
    wipe(&mut init);
    wipe(&mut wait);
    println!("{side} {op}: {}", if code.is_ok() { "ran" } else { "REFUSED" });
}

fn wipe(b: &mut [u8]) {
    for x in b {
        unsafe { std::ptr::write_volatile(x, 0) }
    }
}

/// What a child is given: both devices' keys, the random bytes of all three
/// steps, the response and the finish. It does `op` of its `side`.
fn child(side: &str, op: &str, len: usize) {
    let mut b = vec![0u8; len];
    let mut stdin = std::fs::File::open("/proc/self/fd/0").unwrap();
    stdin.read_exact(&mut b).unwrap();
    let who = |k: &[u8]| Who { ec: k[..32].try_into().unwrap(), seed: k[32..64].try_into().unwrap(), fail: 0, claim: None };
    // The control takes the keys apart and wipes them too: what the harness
    // itself leaves is seen there.
    if side != "kept" {
        let (keys, rest) = b.split_at(64);
        let (random, rest) = rest.split_at(144);
        let (offer, rest) = rest.split_at(OFFER);
        let n = u32::from_le_bytes(rest[..4].try_into().unwrap()) as usize;
        let (first, second) = rest[4..].split_at(n);
        let mut me = who(keys);
        match (side, op) {
            // Only the first step of each: an app waits for the other device here.
            ("blood", "offer") => wipe(&mut blood::new(1, &me, &random[..80]).0.unwrap()),
            ("rust", "offer") => drop(rust::new(1, &me, &random[..80]).0.unwrap()),
            ("blood", "answer") => wipe(&mut blood::respond(offer, &me, &NONE, random).0.unwrap()),
            ("rust", "answer") => drop(rust::respond(offer, &me, &NONE, random).0.unwrap()),
            // The answer's tag is wrong: it ends right after the ECDH.
            ("blood" | "rust", "refused") => {
                let mut bad = first.to_vec();
                bad[33 + 49 + 1184 + 1952 + 5] ^= 1;
                if side == "blood" {
                    let mut i = blood::new(1, &me, &random[..80]).0.unwrap();
                    assert!(blood::finish(&i, &me, &bad, &NONE, &random[80..]).0.is_err());
                    wipe(&mut i);
                } else {
                    let i = rust::new(1, &me, &random[..80]).0.unwrap();
                    assert!(rust::finish(i, &me, &bad, &NONE, &random[80..]).0.is_err());
                }
            }
            ("blood", "initiator") => {
                let mut i = blood::new(1, &me, &random[..80]).0.unwrap();
                let mut f = blood::finish(&i, &me, first, &NONE, &random[80..]).0.unwrap();
                wipe(&mut i);
                wipe(&mut f);
            }
            ("rust", "initiator") => {
                let i = rust::new(1, &me, &random[..80]).0.unwrap();
                drop(rust::finish(i, &me, first, &NONE, &random[80..]).0.unwrap());
            }
            ("blood", "responder") => {
                let mut r = blood::respond(offer, &me, &NONE, random).0.unwrap();
                let at = 4 + first.len();
                let mut s = blood::complete(&r[at..], second).unwrap();
                wipe(&mut r);
                wipe(&mut s);
            }
            ("rust", "responder") => {
                let r = rust::respond(offer, &me, &NONE, random).0.unwrap().1;
                drop(rust::complete(r, second).unwrap());
            }
            _ => {}
        }
        wipe(&mut me.ec);
        wipe(&mut me.seed);
    }
    if side != "kept" {
        wipe(&mut b);
    }
    std::io::stdout().write_all(b"r").unwrap();
    std::io::stdout().flush().unwrap();
    let _ = stdin.read(&mut [0u8; 1]);
}

/// Places of the child's memory with 8 bytes or more of a form, by the kind
/// of memory; the longest; and how many different bytes of the form there are
/// in all of them, of how many (runs of 8 can add up to a whole secret).
type Line = (String, usize, usize, usize, usize);
fn scan(pid: u32, forms: &[(String, Vec<u8>)]) -> Vec<Line> {
    use std::os::unix::fs::FileExt;
    let maps = std::fs::read_to_string(format!("/proc/{pid}/maps")).unwrap();
    let mem = std::fs::File::open(format!("/proc/{pid}/mem")).unwrap();
    let mut found: Vec<(String, usize, usize, Vec<bool>)> = vec![];
    for line in maps.lines() {
        let f: Vec<&str> = line.split_whitespace().collect();
        if !f[1].starts_with("rw") || f.get(5).is_some_and(|p| p.starts_with("[v")) {
            continue;
        }
        let (a, z) = f[0].split_once('-').unwrap();
        let (a, z) = (u64::from_str_radix(a, 16).unwrap(), u64::from_str_radix(z, 16).unwrap());
        let mut m = vec![0u8; (z - a) as usize];
        if mem.read_exact_at(&mut m, a).is_err() {
            println!("  NOT READ: {} bytes", m.len());
            continue;
        }
        let kind = if f.get(5) == Some(&"[stack]") { "stack" } else { "heap" };
        for (name, form) in forms {
            let mut i = 0;
            while i + 8 <= m.len() {
                let Some(at) = form.windows(8).position(|x| x == &m[i..i + 8]) else {
                    i += 1;
                    continue;
                };
                let n = m[i..].iter().zip(&form[at..]).take_while(|(x, y)| x == y).count();
                let label = format!("{name}, {kind}");
                if !found.iter().any(|f| f.0 == label) {
                    found.push((label.clone(), 0, 0, vec![false; form.len()]));
                }
                let (_, c, most, seen) = found.iter_mut().find(|f| f.0 == label).unwrap();
                (*c, *most) = (*c + 1, (*most).max(n));
                seen[at..at + n].fill(true);
                i += n;
            }
        }
    }
    found.into_iter().map(|(l, c, m, seen)| (l, c, m, seen.iter().filter(|x| **x).count(), seen.len())).collect()
}

fn residue() {
    use p384::elliptic_curve::ff::PrimeField;
    let me = std::env::current_exe().unwrap();
    for op in ["offer", "initiator", "refused", "answer", "responder"] {
        let asks = op != "answer" && op != "responder";
        for side in ["none", "kept", "blood", "rust"] {
            let mut lines: std::collections::BTreeMap<Line, u64> = Default::default();
            const RUNS: u64 = 3;
            for seed in 1..=RUNS {
                let c = case(seed);
                let init = blood::new(1, &c.a, &c.r1).0.unwrap();
                let offer = &init[..OFFER];
                let (response, _) = two(&blood::respond(offer, &c.b, &NONE, &c.r2).0.unwrap());
                let (finish, _) = two(&blood::finish(&init, &c.a, &response, &NONE, &c.r3).0.unwrap());
                let scalar = |b: &[u8]| p384::Scalar::from_repr(b.try_into().unwrap()).unwrap();
                let (k, mine) = (scalar(&c.r1[..48]), scalar(if asks { &c.r1[..48] } else { &c.r2[..48] }));
                let mont = (0..384).fold(mine, |a, _| a + a);
                let limbs = |s: &p384::Scalar| s.to_repr().iter().rev().copied().collect::<Vec<u8>>();
                let who = if asks { &c.a } else { &c.b };
                // The device's P-256 key, which signs (here in the test identity).
                let d = p256::Scalar::from_repr(who.ec.into()).unwrap();
                let turned = |s: &p256::Scalar| s.to_repr().iter().rev().copied().collect::<Vec<u8>>();
                let mut forms: Vec<(String, Vec<u8>)> = vec![
                    ("P-256 key, bytes".into(), who.ec.to_vec()),
                    ("P-256 key, limbs".into(), turned(&d)),
                    ("P-256 key, Montgomery".into(), turned(&(0..256).fold(d, |a, _| a + a))),
                    ("ephemeral scalar, bytes".into(), mine.to_repr().to_vec()),
                    ("ephemeral scalar, limbs".into(), limbs(&mine)),
                    ("ephemeral scalar, Montgomery".into(), limbs(&mont)),
                    ("ML-DSA seed".into(), who.seed.to_vec()),
                    // The secret K of its expanded key, after the public rho.
                    ("ML-DSA key's K".into(), blood::identity(3, who, &[]).unwrap()[32..64].to_vec()),
                ];
                if asks { forms.push(("KEM randomness".into(), c.r3[..32].to_vec())) } else { forms.push(("KEM seed".into(), c.r2[48..112].to_vec())) }
                forms.extend(forge::secrets(&k, offer, &response, &finish, &c.r2[48..112]).into_iter().map(|(n, b)| (n.to_owned(), b)));
                let x = forms.iter().find(|(n, _)| n == "ECDH x").unwrap().1.iter().rev().copied().collect();
                forms.push(("ECDH x, limbs".into(), x));
                let random = if asks { [&c.r1[..], &c.r3].concat() } else { c.r2.clone() };
                let given = [&who.ec[..], &who.seed, &random, offer, &(response.len() as u32).to_le_bytes(), &response, &finish].concat();
                let mut p = std::process::Command::new(&me)
                    .args(["child", side, op, &given.len().to_string()])
                    .stdin(std::process::Stdio::piped())
                    .stdout(std::process::Stdio::piped())
                    .spawn()
                    .unwrap();
                p.stdin.as_mut().unwrap().write_all(&given).unwrap();
                p.stdout.as_mut().unwrap().read_exact(&mut [0u8; 1]).unwrap();
                for l in scan(p.id(), &forms) {
                    *lines.entry(l).or_default() += 1;
                }
                drop(p.stdin.take());
                assert!(p.wait().unwrap().success());
            }
            println!("{op}, {side}:{}", if lines.is_empty() { " nothing found" } else { "" });
            for ((l, n, most, bytes, of), runs) in lines {
                println!("    {l}: {n} places, longest {most} bytes, {bytes} of {of} in all ({runs} of {RUNS} runs)");
            }
        }
    }
}

fn main() {
    let a: Vec<String> = std::env::args().skip(1).collect();
    match a.iter().map(String::as_str).collect::<Vec<_>>()[..] {
        ["taint", side, op] => taint(side, op),
        ["child", side, op, len] => child(side, op, len.parse().unwrap()),
        ["residue"] => residue(),
        _ => panic!("secrets taint <blood|rust> <new|respond|finish|complete|seal|open|to_qr|from_qr> | secrets residue"),
    }
}

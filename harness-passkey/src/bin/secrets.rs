//! EXPERIMENT (reports/crypto/passkey.md), Linux x86-64 only. Two checks of
//! what the compiled code does with a private key, of Blood and of the Rust
//! alike. Nothing printed is a key: names, counts and lengths only.
//!
//! 1. What branches on it, or uses it as an address. The key is marked as
//!    undefined memory (a memcheck client request) and valgrind reports every
//!    conditional jump and every address made from it:
//!        valgrind --error-limit=no --num-callers=6 secrets <mark|plain> <op>
//!    For what the key does once its JSON is read: notes/after_parse.py, on
//!    `secrets plain`, the same call with nothing marked.
//! 2. What is left of it. A child process makes one call, wipes the buffers
//!    it was given and stops; its parent reads all the child's writable
//!    memory (stacks, dead frames, heap) and counts the places that hold 8 or
//!    more bytes of the key, in the forms listed in `forms`:
//!        secrets residue
//!    `none` is the child that calls nothing (must be 0), `kept` the one that
//!    does not wipe its buffers (must not be).
//!
//! op: create, json, cose, register, assert.

use p256::elliptic_curve::ff::PrimeField;
use p256::Scalar;
use std::io::{Read, Write};
use vpk_passkey::*;

const OPS: [&str; 5] = ["create", "json", "cose", "register", "assert"];
const HASH: [u8; 32] = [7; 32];

#[inline(never)]
fn call(side: &str, op: &str, input: &[u8]) -> Out {
    let b = side == "blood";
    match op {
        "create" if b => blood::create("example.com", b"user-1", "jo", "", 7, input),
        "create" => rust::create("example.com", b"user-1", "jo", "", 7, input).0,
        "json" if b => blood::json(input),
        "json" => rust::json(input),
        "cose" if b => blood::public(COSE, input),
        "cose" => rust::public(COSE, input),
        "register" if b => blood::register(input, &HASH),
        "register" => rust::register(input, &HASH),
        "assert" if b => blood::assert(input, &HASH),
        "assert" => rust::assert(input, &HASH),
        _ => panic!("no such operation"),
    }
}

/// The random bytes of `create` or a stored passkey, the key drawn from
/// `seed`, and where in it the key is.
fn input(op: &str, seed: u64) -> (Vec<u8>, std::ops::Range<usize>, [u8; 32]) {
    let mut r = Rng::new(seed);
    let key: [u8; 32] = loop {
        let k: [u8; 32] = r.bytes(32).try_into().unwrap();
        if bool::from(Scalar::from_repr(k.into()).is_some()) {
            break k;
        }
    };
    if op == "create" {
        return ([&key[..], &r.bytes(16)].concat(), 0..32, key);
    }
    let head = format!(
        "{{\"rp_id\":\"example.com\",\"credential_id\":\"{}\",\"user_handle\":\"{}\",\"user_name\":\"jo\",\"private_key\":\"",
        hex::encode(r.bytes(16)),
        hex::encode(r.bytes(6))
    );
    let at = head.len();
    (format!("{head}{}\",\"created_at\":7}}", hex::encode(key)).into_bytes(), at..at + 64, key)
}

fn wipe(b: &mut [u8]) {
    for x in b {
        unsafe { std::ptr::write_volatile(x, 0) }
    }
}

/// A valgrind client request; it does nothing outside valgrind.
#[cfg(target_arch = "x86_64")]
fn client_request(code: u64, addr: *const u8, len: usize) {
    let args: [u64; 6] = [code, addr as u64, len as u64, 0, 0, 0];
    unsafe {
        std::arch::asm!(
            "rol rdi, 3", "rol rdi, 13", "rol rdi, 61", "rol rdi, 51", "xchg rbx, rbx",
            in("rax") args.as_ptr(), inout("rdx") 0u64 => _, inout("rdi") 0u64 => _,
        );
    }
}
#[cfg(not(target_arch = "x86_64"))]
fn client_request(_: u64, _: *const u8, _: usize) {
    panic!("x86-64 only");
}
const MAKE_UNDEFINED: u64 = 0x4d43_0001;
const MAKE_DEFINED: u64 = 0x4d43_0002;

fn mark(side: &str, op: &str, seed: u64, key_too: bool) {
    let (mut b, at, _) = input(op, seed);
    if key_too {
        client_request(MAKE_UNDEFINED, b[at.clone()].as_ptr(), at.len());
    }
    let out = call(side, op, &b);
    client_request(MAKE_DEFINED, b.as_ptr(), b.len());
    client_request(MAKE_DEFINED, (&raw const out).cast(), size_of_val(&out));
    println!("{side} {op}: {}", if out.is_ok() { "answered" } else { "refused" });
    wipe(&mut b);
}

/// The input comes by a pipe, straight into its buffer; one call; then the
/// buffers are wiped and the process waits to be read.
fn child(side: &str, op: &str, len: usize) {
    let mut b = vec![0u8; len];
    let mut stdin = std::fs::File::open("/proc/self/fd/0").unwrap();
    stdin.read_exact(&mut b).unwrap();
    if side == "blood" || side == "rust" {
        let Ok(mut o) = call(side, op, &b) else { panic!("refused") };
        wipe(&mut o);
    }
    if side != "kept" {
        wipe(&mut b);
    }
    std::io::stdout().write_all(b"r").unwrap();
    std::io::stdout().flush().unwrap();
    let _ = stdin.read(&mut [0u8; 1]);
}

/// The forms a key or a nonce could lie about in.
fn forms(key: &[u8; 32], op: &str, answer: &[u8]) -> Vec<(&'static str, Vec<u8>)> {
    let limbs = |s: &Scalar| -> Vec<u8> { s.to_repr().iter().rev().copied().collect() };
    // Times 2^256: Montgomery form.
    let mont = |s: &Scalar| (0..256).fold(*s, |a, _| a + a);
    let d = Scalar::from_repr((*key).into()).unwrap();
    let mut f = vec![
        ("key, bytes", key.to_vec()),
        ("key, hex", hex::encode(key).into_bytes()),
        ("key, limbs", limbs(&d)),
        ("key, Montgomery", limbs(&mont(&d))),
    ];
    if op == "assert" {
        // The nonce, from the signature and the key: (z + r d) / s.
        use sha2::Digest;
        let a = parts(answer, 4).unwrap();
        let sig = p256::ecdsa::Signature::from_der(&a[3]).unwrap();
        let z = <Scalar as p256::elliptic_curve::ops::Reduce<p256::FieldBytes>>::reduce(&sha2::Sha256::digest([&a[2][..], &HASH].concat()));
        let k = (z + *sig.r() * d) * sig.s().invert().unwrap();
        let kb: [u8; 32] = k.to_repr().into();
        f.push(("nonce, bytes", kb.to_vec()));
        f.push(("nonce, limbs", limbs(&k)));
        f.push(("nonce, Montgomery", limbs(&mont(&k))));
        f.push(("nonce inverse, Montgomery", limbs(&mont(&k.invert().unwrap()))));
        f.push(("r times the key, Montgomery", limbs(&mont(&(*sig.r() * d)))));
        f.push(("z + r times the key, Montgomery", limbs(&mont(&(z + *sig.r() * d)))));
    }
    f
}

/// How many separate places of the child's memory hold 8 bytes or more of
/// each form, by the kind of memory; the longest; and how much of the form can
/// be put together from all of them, which is what tells how bad it is.
fn scan(pid: u32, forms: &[(&'static str, Vec<u8>)]) -> Vec<String> {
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
            println!("  NOT READ: {} bytes of {}", m.len(), f.get(5).unwrap_or(&"anonymous"));
            continue;
        }
        let kind = match f.get(5) {
            Some(&"[stack]") => "stack",
            Some(&"[heap]") => "heap",
            Some(_) => "data",
            None => "anonymous",
        };
        for (name, form) in forms {
            let mut i = 0;
            while i + 8 <= m.len() {
                let w = &m[i..i + 8];
                let Some(at) = form.windows(8).position(|x| x == w) else {
                    i += 1;
                    continue;
                };
                let n = m[i..].iter().zip(&form[at..]).take_while(|(x, y)| x == y).count();
                let label = format!("{name} on the {kind}");
                let at_ = match found.iter().position(|f| f.0 == label) {
                    Some(i) => i,
                    None => {
                        found.push((label, 0, 0, vec![false; form.len()]));
                        found.len() - 1
                    }
                };
                let f = &mut found[at_];
                (f.1, f.2) = (f.1 + 1, f.2.max(n));
                f.3[at..at + n].fill(true);
                i += n;
            }
        }
    }
    found.into_iter().map(|(l, c, n, seen)| format!("{l}: {c} (longest {n} bytes; {} of its {} bytes in all)", seen.iter().filter(|x| **x).count(), seen.len())).collect()
}

fn residue() {
    let me = std::env::current_exe().unwrap();
    for op in OPS {
        for side in ["none", "kept", "blood", "rust"] {
            let mut lines: Vec<(String, usize)> = vec![];
            const RUNS: u64 = 5;
            for seed in 1..=RUNS {
                let (b, _, key) = input(op, seed);
                let answer = rust::assert(&input("assert", seed).0, &HASH).unwrap();
                let mut c = std::process::Command::new(&me)
                    .args(["child", side, op, &b.len().to_string()])
                    .stdin(std::process::Stdio::piped())
                    .stdout(std::process::Stdio::piped())
                    .spawn()
                    .unwrap();
                c.stdin.as_mut().unwrap().write_all(&b).unwrap();
                let mut ready = [0u8; 1];
                c.stdout.as_mut().unwrap().read_exact(&mut ready).unwrap();
                for l in scan(c.id(), &forms(&key, op, &answer)) {
                    match lines.iter_mut().find(|(x, _)| *x == l) {
                        Some((_, n)) => *n += 1,
                        None => lines.push((l, 1)),
                    }
                }
                drop(c.stdin.take());
                assert!(c.wait().unwrap().success());
            }
            println!("{op}, {side}: {}", if lines.is_empty() { format!("nothing found ({RUNS} keys)") } else { String::new() });
            for (l, n) in lines {
                println!("    {l}, {n} of {RUNS} keys");
            }
        }
    }
}

/// For notes/at_return.py: the forms to look for, and what the child is given.
/// In files, not shown. `how` spoils the stored passkey so that Blood refuses
/// it after having read the key: "id", an id too long; "high", a key over the
/// order; "long", a key of 33 bytes; "tail", a comma after the last field.
fn write_needles(op: &str, seed: &str, how: &str, needles: &str, given: &str) {
    let seed = seed.parse().unwrap();
    let (mut b, at, mut key) = input(op, seed);
    let answer = rust::assert(&input("assert", seed).0, &HASH).unwrap();
    let list = if how == "high" {
        key[..8].fill(0xff);
        b[at.clone()].copy_from_slice(hex::encode(key).as_bytes());
        // Not the first eight bytes: ff is everywhere.
        let turned = key[8..].iter().rev().copied().collect();
        vec![("key, bytes", key[8..].to_vec()), ("key, hex", hex::encode(&key[8..]).into_bytes()), ("key, limbs", turned)]
    } else {
        forms(&key, op, &answer)
    };
    let mut put = |after: &str, more: &str| {
        let s = String::from_utf8(b.clone()).unwrap();
        assert_eq!(s.matches(after).count(), 1);
        b = s.replace(after, &format!("{after}{more}")).into_bytes();
    };
    match how {
        "" | "high" => {}
        "id" => put("\"credential_id\":\"", &"ab".repeat(1100)),
        "long" => put("\"private_key\":\"", "01"),
        "tail" => put("\"created_at\":7", ","),
        _ => panic!("how"),
    }
    let mut n = Vec::new();
    for (name, form) in list {
        for part in [name.as_bytes(), &form] {
            n.extend_from_slice(&(part.len() as u32).to_le_bytes());
            n.extend_from_slice(part);
        }
    }
    std::fs::write(needles, n).unwrap();
    std::fs::write(given, b).unwrap();
}

fn main() {
    let a: Vec<String> = std::env::args().collect();
    match a.iter().map(String::as_str).collect::<Vec<_>>()[1..] {
        ["mark", side, op] => mark(side, op, 1, true),
        ["plain", side, op] => mark(side, op, 1, false),
        ["plain", side, op, seed] => mark(side, op, seed.parse().unwrap(), false),
        ["child", side, op, len] => child(side, op, len.parse().unwrap()),
        ["residue"] => residue(),
        ["needles", op, seed, needles, given] => write_needles(op, seed, "", needles, given),
        ["needles", op, seed, how, needles, given] => write_needles(op, seed, how, needles, given),
        _ => panic!("secrets <mark|plain> <blood|rust> <op> [seed] | secrets residue"),
    }
}

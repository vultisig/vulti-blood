//! blood/passkey against vulti-core's passkey.rs on random, edge and damaged
//! input. Every case comes from (VPK_SEED, its number) alone, so a failure
//! replays:
//!     VPK_SEED=<seed> VPK_FIRST=<case> VPK_CASES=1 cargo test --offline --release --test differential <test name>
//! VPK_PERCENT scales every count (100 by default: the counts of the report).
//!
//! Both sides answer each case with bytes or a refusal code; the two answers
//! must be the same, refusals included. Nothing printed is a key: lengths
//! and codes only.

use serde_json::{json, Value};
use vpk_passkey::*;

fn env(name: &str, default: u64) -> u64 {
    std::env::var(name).map_or(default, |v| {
        let v = v.trim();
        v.strip_prefix("0x").map_or_else(|| v.parse().expect(name), |h| u64::from_str_radix(h, 16).expect(name))
    })
}

struct Run {
    name: &'static str,
    seed: u64,
    first: u64,
    cases: u64,
    compared: u64,
    mismatches: u64,
    bad: Vec<String>,
    refused: u64,
    notes: Vec<(&'static str, u64)>,
}

impl Run {
    fn new(name: &'static str, salt: u64, default_cases: u64) -> Self {
        let seed = env("VPK_SEED", 0x5650_4b2d_7061_7373) ^ salt;
        let cases = env("VPK_CASES", default_cases * env("VPK_PERCENT", 100) / 100);
        Run { name, seed, first: env("VPK_FIRST", 0), cases, compared: 0, mismatches: 0, bad: vec![], refused: 0, notes: vec![] }
    }

    fn rng(&self, i: u64) -> Rng {
        Rng::for_case(self.seed, i)
    }

    fn count(&mut self, what: &'static str) {
        match self.notes.iter_mut().find(|(w, _)| *w == what) {
            Some((_, n)) => *n += 1,
            None => self.notes.push((what, 1)),
        }
    }

    fn fail(&mut self, i: u64, what: &str, detail: String) {
        self.mismatches += 1;
        if self.bad.len() < 30 {
            self.bad.push(format!("case {i} (VPK_FIRST={i} VPK_CASES=1): {what}: {detail}"));
        }
    }

    /// The two answers are the same bytes or the same refusal.
    fn same(&mut self, i: u64, what: &'static str, b: &Out, r: &Out) -> bool {
        self.compared += 1;
        self.count(what);
        if r.is_err() {
            self.refused += 1;
        }
        if b != r {
            let show = |o: &Out| match o {
                Ok(v) => format!("{} bytes", v.len()),
                Err(c) => format!("code {c}"),
            };
            let at = match (b, r) {
                (Ok(x), Ok(y)) => format!(", first difference at byte {}", x.iter().zip(y).position(|(a, b)| a != b).unwrap_or(x.len().min(y.len()))),
                _ => String::new(),
            };
            self.fail(i, what, format!("blood {} (trap {}), rust {}{at}", show(b), blood::last_trap(), show(r)));
            return false;
        }
        true
    }

    fn check(&mut self, i: u64, what: &'static str, ok: bool) {
        self.compared += 1;
        self.count(what);
        if !ok {
            self.fail(i, what, "not as expected".into());
        }
    }

    fn done(self) {
        println!(
            "{}: {} cases from {} (seed {:#x}), {} comparisons, {} refusals among them, {} mismatches",
            self.name, self.cases, self.first, self.seed, self.compared, self.refused, self.mismatches
        );
        for (w, n) in &self.notes {
            println!("    {w}: {n}");
        }
        for b in &self.bad {
            println!("  MISMATCH {b}");
        }
        assert_eq!(self.mismatches, 0, "{}: {} mismatches", self.name, self.mismatches);
        assert!(self.compared > 0);
    }
}

// ------------------------------------------------------------ generators

const SPACES: &[&str] =
    &[" ", "\t", "\n", "\r", "\u{b}", "\u{c}", "\u{85}", "\u{a0}", "\u{1680}", "\u{2003}", "\u{200a}", "\u{200b}", "\u{2028}", "\u{202f}", "\u{205f}", "\u{3000}", "\u{feff}", "\u{1c}", "\u{1f}"];
const TLDS: &[&str] = &["com", "org", "co.uk", "com.au", "io", "dev", "okta.com", "amazonaws.com", "test", "localhost", "blogspot.com", "gov.uk"];

fn label(r: &mut Rng) -> String {
    const A: &[u8] = b"abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-";
    (0..1 + r.upto(9)).map(|_| *r.pick(A) as char).collect()
}

/// A host name that is mostly a good rpId: labels, any letter case.
fn name(r: &mut Rng) -> String {
    let mut s = String::new();
    for _ in 0..r.upto(3) {
        s += &label(r);
        s.push('.');
    }
    s += &label(r);
    s.push('.');
    s += r.pick(TLDS);
    s
}

const ODD_HOSTS: &[&str] = &[
    "", ".", "..", " ", "10.0.0.1", "127.1", "0x7f.1", "0X7F.1", "017700000001", "1.2.3", "1.2.3.4.5", "256.1.1.1", "[::1]", "::1",
    "::ffff:1.2.3.4", "2001:db8::1", "[2001:DB8::1]", "a.0x", "a.09", "a.08", "nas.01", "a.0xg", "1e3.com", "a..b", "-a.com", "a_b.com",
    "exa mple.com", "b\u{fc}cher.de", "xn--bcher-kva.example", "[abc]", "[", "]", "[]", "a.b.", "163", "0", "0x", "00", "1.", "09", "0xg",
    "999999999999999999999", "0xffffffffffffffffffffff", "a.99999999999999999999999", "a.0xFFFFFFFFFFFFFFFFFFFF", "1.2.3.4", "01.2.3.4",
    "1.2.3.04", "0.0.0.0", "255.255.255.255", "255.255.255.256", "4294967295", "4294967296", "1.16777215", "1.16777216", "0x.0x.0x.0x",
    "a.1", "a.b.c.1", "1.a", "::", "1::", "::1.2.3.4", "1:2:3:4:5:6:7:8", "1:2:3:4:5:6:7:8:9", "fe80::1%eth0", "localhost", "LOCALHOST",
    "com", "co.uk", "example.com", "Example.COM", "www.example.com", "okta.com", "acme.okta.com", "www.okta.com", "a.b.okta.com",
    "example.com:443", "https://example.com", "example.com/", "user@example.com", "example.com.", "example.com..", "example.com ...",
    "example.com .", "10.0.0.1 .", "127.1\t.", "[::1] .", "\u{a0}example.com\u{a0}.\u{a0}", "0x7f.1\u{3000}..", "a.\u{661}", "a.١٢",
    "a.0x\u{ff11}", "ＥＸＡＭＰＬＥ.com", "a.İ", "a\0b.com", "a.b\0",
];

/// An rpId, a host or what someone passes for one: good names, the odd ones
/// above, and both with white space, dots and stray characters around.
fn hostish(r: &mut Rng) -> String {
    let mut s = match r.upto(9) {
        0..=3 => name(r),
        4..=7 => (*r.pick(ODD_HOSTS)).to_owned(),
        8 => {
            // Around the length limit of 253.
            let n = 248 + r.upto(8) as usize;
            let mut s = String::new();
            while s.len() < n {
                s += &label(r);
                s.push('.');
            }
            s.truncate(n - 2);
            s + ".a"
        }
        _ => {
            // Numbers in the last label, in every radix.
            let last = match r.upto(5) {
                0 => format!("{}", r.u64() >> r.upto(63)),
                1 => format!("0x{:x}", r.u64() >> r.upto(63)),
                2 => format!("0{:o}", r.u64() >> r.upto(63)),
                3 => format!("0X{:X}", r.upto(300)),
                4 => format!("{}a", r.upto(300)),
                _ => format!("0{}", r.upto(99)),
            };
            let mut s = String::new();
            for _ in 0..r.upto(4) {
                s += &match r.upto(3) {
                    0 => label(r),
                    1 => format!("{}", r.upto(300)),
                    2 => format!("0x{:x}", r.upto(300)),
                    _ => format!("0{:o}", r.upto(300)),
                };
                s.push('.');
            }
            s + &last
        }
    };
    if r.chance(3) {
        // A character changed, put in or taken out.
        let mut c: Vec<char> = s.chars().collect();
        let odd = ['.', ' ', '-', '_', '[', ']', ':', '0', 'x', 'X', '9', 'g', '\u{a0}', '\u{e9}', '%', '/', '\t', 'A'];
        let at = r.upto(c.len() as u64) as usize;
        match r.upto(2) {
            0 if at < c.len() => c[at] = *r.pick(&odd),
            1 if at < c.len() => {
                c.remove(at);
            }
            _ => c.insert(at.min(c.len()), *r.pick(&odd)),
        }
        s = c.into_iter().collect();
    }
    if r.chance(3) {
        s = format!("{}{}", r.pick(SPACES), s);
    }
    if r.chance(3) {
        for _ in 0..1 + r.upto(2) {
            s += if r.chance(2) { "." } else { r.pick(SPACES) };
        }
    }
    s
}

/// A user name or display name: letters of several scripts, white space at
/// the ends, quotes, control characters.
fn person(r: &mut Rng) -> String {
    const PIECES: &[&str] =
        &["jo", "Jo", "@", "example.com", " ", "\u{e9}", "\u{4e2d}", "\u{1f511}", "\"", "\\", "\n", "\u{1}", "\u{7f}", "/", "<", "\u{2028}", "amy", ".", "\u{a0}", "\u{3000}", "\t", "\u{200b}", "\u{feff}"];
    (0..r.upto(6)).map(|_| *r.pick(PIECES)).collect()
}

/// Bytes for `create` to draw from: enough for a key and an id, with
/// candidates a key cannot be in front, sometimes.
fn stream(r: &mut Rng) -> Vec<u8> {
    const N: [u8; 32] = [
        0xff, 0xff, 0xff, 0xff, 0, 0, 0, 0, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xbc, 0xe6, 0xfa, 0xad, 0xa7, 0x17, 0x9e, 0x84, 0xf3,
        0xb9, 0xca, 0xc2, 0xfc, 0x63, 0x25, 0x51,
    ];
    let mut s = Vec::new();
    while r.chance(8) {
        match r.upto(3) {
            0 => s.extend_from_slice(&[0u8; 32]),
            1 => s.extend_from_slice(&N),
            2 => {
                // Just above n.
                let mut c = N;
                c[31] += 1 + r.upto(100) as u8;
                s.extend_from_slice(&c);
            }
            _ => s.extend_from_slice(&[0xff; 32]),
        }
    }
    if r.chance(40) {
        // n - 1: the largest key.
        let mut c = N;
        c[31] -= 1;
        s.extend_from_slice(&c);
    } else if r.chance(40) {
        let mut c = [0u8; 32];
        c[31] = 1;
        s.extend_from_slice(&c);
    }
    let more = r.bytes(48 + 64);
    s.extend_from_slice(&more);
    s
}

/// A passkey made by the Rust, as its JSON.
fn made(r: &mut Rng) -> Vec<u8> {
    let n = 1 + r.upto(63) as usize;
    let handle = r.bytes(n);
    let random = r.bytes(160);
    let (j, _) = rust::create(&name(r), &handle, &person(r), &person(r), r.u64() >> r.upto(63), &random);
    j.expect("a good name makes a passkey")
}

fn with(json: &[u8], member: &str, v: Value) -> Vec<u8> {
    let mut o: Value = serde_json::from_slice(json).unwrap();
    o[member] = v;
    serde_json::to_vec(&o).unwrap()
}

fn sec1_of_spki(spki: &[u8]) -> &[u8] {
    &spki[26..]
}

// ------------------------------------------------------------------ tests

/// 50,000 credential creations from the same random stream: the passkey
/// (key, credential id, names) as JSON, how many random bytes were drawn,
/// the COSE key, the SPKI, the whole registration with its attestation
/// object, and the identity.
#[test]
fn creations() {
    let mut run = Run::new("creations", 0x11, 50_000);
    for i in run.first..run.first + run.cases {
        let mut r = run.rng(i);
        let rp = if r.chance(10) { hostish(&mut r) } else { name(&mut r) };
        let n = 1 + r.upto(63) as usize;
        let handle = r.bytes(n);
        let (user, shown, now) = (person(&mut r), person(&mut r), r.u64() >> r.upto(63));
        let random = stream(&mut r);
        let (rj, used) = rust::create(&rp, &handle, &user, &shown, now, &random);
        // Blood is given exactly the bytes Rust drew: it must need no more...
        let bj = blood::create(&rp, &handle, &user, &shown, now, &random[..used]);
        if !run.same(i, "create: passkey JSON (key, credential id, names)", &bj, &rj) {
            continue;
        }
        let Ok(j) = rj else { continue };
        if used > 48 {
            run.count("  of them with candidates refused first");
        }
        // ... and no fewer.
        run.check(i, "create: one random byte fewer is NO_RANDOM", blood::create(&rp, &handle, &user, &shown, now, &random[..used - 1]) == Err(NO_RANDOM));
        let p: Value = serde_json::from_slice(&j).unwrap();
        run.check(i, "create: key is bytes of the stream, id the 16 after", {
            let key = hex::decode(p["private_key"].as_str().unwrap()).unwrap();
            let id = hex::decode(p["credential_id"].as_str().unwrap()).unwrap();
            key == random[used - 48..used - 16] && id == random[used - 16..used]
        });
        let cose = rust::public(COSE, &j);
        run.same(i, "public_key_cose", &blood::public(COSE, &j), &cose);
        run.same(i, "public_key_spki", &blood::public(SPKI, &j), &rust::public(SPKI, &j));
        run.same(i, "identity", &blood::public(IDENTITY, &j), &rust::public(IDENTITY, &j));
        let hash = r.bytes(32);
        let (br, rr) = (blood::register(&j, &hash), rust::register(&j, &hash));
        if run.same(i, "register: id, attestation object, authenticator data, COSE, SPKI", &br, &rr) {
            // Blood's attestation object, read by an independent CBOR reader.
            let reg = parts(&br.unwrap(), 5).unwrap();
            let att: ciborium::Value = ciborium::from_reader(reg[1].as_slice()).unwrap();
            let m = att.as_map().unwrap();
            let ok = m.len() == 3
                && m[0] == (ciborium::Value::from("fmt"), ciborium::Value::from("none"))
                && m[1] == (ciborium::Value::from("attStmt"), ciborium::Value::Map(vec![]))
                && m[2].0 == ciborium::Value::from("authData")
                && m[2].1.as_bytes() == Some(&reg[2])
                && reg[2][32] == 0x5d
                && reg[2][33..37] == [0; 4]
                && reg[2][55 + 16..] == reg[3][..]
                && Ok(&reg[3]) == cose.as_ref();
            // And written again by it: the same bytes, so the form is the
            // one a canonical writer gives.
            let mut again = Vec::new();
            ciborium::into_writer(&att, &mut again).unwrap();
            let key: ciborium::Value = ciborium::from_reader(reg[3].as_slice()).unwrap();
            let mut key_again = Vec::new();
            ciborium::into_writer(&key, &mut key_again).unwrap();
            run.check(i, "attestation object read and rewritten by ciborium", ok && again == reg[1] && key_again == reg[3]);
        }
    }
    run.done();
}

/// 50,000 sign-ins: random passkeys (keys of 24 to 32 bytes among them),
/// random client data hashes. The signature is the same bytes, Blood's is
/// taken by the Rust side (the `p256` crate), Rust's by Blood, and neither
/// for another hash.
#[test]
fn assertions() {
    let mut run = Run::new("assertions", 0x22, 50_000);
    for i in run.first..run.first + run.cases {
        let mut r = run.rng(i);
        let mut j = made(&mut r);
        if r.chance(8) {
            // A short key, as `SigningKey::from_slice` reads one.
            let n = 24 + r.upto(7) as usize;
            let mut k = r.bytes(n);
            k[0] |= 1;
            j = with(&j, "private_key", json!(hex::encode(k)));
            run.count("  keys of 24 to 31 bytes");
        }
        if r.chance(8) {
            let n = r.upto(1200) as usize;
            j = with(&j, "credential_id", json!(hex::encode(r.bytes(n))));
        }
        let hash = r.bytes(32);
        let (ba, ra) = (blood::assert(&j, &hash), rust::assert(&j, &hash));
        if !run.same(i, "assert: id, user handle, authenticator data, signature", &ba, &ra) {
            continue;
        }
        let a = parts(&ba.unwrap(), 4).unwrap();
        let spki = rust::public(SPKI, &j).unwrap();
        let key = sec1_of_spki(&spki);
        let rp = serde_json::from_slice::<Value>(&j).unwrap()["rp_id"].as_str().unwrap().to_owned();
        use sha2::Digest;
        run.check(i, "authenticator data: rpIdHash, flags 1d, counter 0, 37 bytes", {
            a[2].len() == 37 && a[2][..32] == sha2::Sha256::digest(rp.as_bytes())[..] && a[2][32] == 0x1d && a[2][33..] == [0; 4]
        });
        let mut msg = a[2].clone();
        msg.extend_from_slice(&hash);
        run.check(i, "Blood's signature verified by the p256 crate", rust::verify(key, &msg, &a[3]) == VALID);
        let ra = parts(&ra.unwrap(), 4).unwrap();
        run.check(i, "Rust's signature verified by Blood", blood::verify(key, &msg, &ra[3]) == VALID);
        let at = r.upto(msg.len() as u64 - 1) as usize;
        msg[at] ^= 1 << r.upto(7);
        run.check(i, "neither verifies for other data", rust::verify(key, &msg, &a[3]) == INVALID && blood::verify(key, &msg, &ra[3]) == INVALID);
    }
    run.done();
}

/// A JSON text damaged: a byte changed, put in or taken out, cut short,
/// a member twice, the array form, odd hex, numbers at the limits.
fn damaged(r: &mut Rng, j: &[u8]) -> Vec<u8> {
    let mut v = j.to_vec();
    if v.is_empty() {
        return b"{".to_vec();
    }
    // What is no object any more is only damaged as bytes.
    let whole = serde_json::from_slice::<Value>(j).is_ok_and(|v| v.is_object());
    match r.upto(if whole { 15 } else { 7 }) {
        0..=2 => {
            let at = r.upto(v.len() as u64 - 1) as usize;
            v[at] = r.u64() as u8;
        }
        3 => {
            let at = r.upto(v.len() as u64 - 1) as usize;
            v[at] ^= 1 << r.upto(7);
        }
        4 => {
            let at = r.upto(v.len() as u64 - 1) as usize;
            v.remove(at);
        }
        5 => {
            let at = r.upto(v.len() as u64) as usize;
            v.insert(at, *r.pick(b"\"\\{}[],:0 9anutfe-.\n\x00\xff\xc3"));
        }
        6 => v.truncate(r.upto(v.len() as u64) as usize),
        7 => {
            let more: &[&[u8]] = &[b" ", b"\n", b"x", b"{}", b",", b"\0", b"\xef\xbb\xbf"];
            if r.chance(2) {
                v.extend_from_slice(r.pick(more));
            } else {
                let mut w = r.pick(more).to_vec();
                w.extend_from_slice(&v);
                v = w;
            }
        }
        8..=11 => {
            // A member set to something else.
            let member = *r.pick(&["rp_id", "credential_id", "user_handle", "user_name", "user_display_name", "private_key", "created_at"]);
            let n = r.upto(70) as usize;
            let values = [
                json!(null), json!(1), json!(-1), json!(1.5), json!(true), json!([]), json!({}), json!(""), json!("0"), json!("0g"), json!("ABCDEF"),
                json!("abcdef"), json!("aBcD"), json!(" 00"), json!("00 "), json!("\u{e9}\u{e9}"), json!(u64::MAX), json!(1e30), json!(hex::encode(r.bytes(n))),
                json!(hex::encode_upper(r.bytes(n))), json!([1, 2]), json!("0x00"),
            ];
            v = with(&v, member, r.pick(&values).clone());
        }
        12 => {
            // A member left out.
            let mut o: Value = serde_json::from_slice(&v).unwrap();
            let member = *r.pick(&["rp_id", "credential_id", "user_handle", "user_name", "user_display_name", "private_key", "created_at"]);
            o.as_object_mut().unwrap().remove(member);
            v = serde_json::to_vec(&o).unwrap();
        }
        13 => {
            // A member twice, or one no version knows.
            let s = String::from_utf8(v).unwrap();
            let extra = *r.pick(&["\"rp_id\":\"a.com\",", "\"created_at\":1,", "\"private_key\":\"00\",", "\"zz\":{\"a\":[1,{\"b\":null}]},", "\"user_display_name\":\"x\",", "\"rp_id\":null,"]);
            v = if r.chance(2) { s.replacen('{', &format!("{{{extra}"), 1) } else { s.replacen('}', &format!(",{}}}", extra.trim_end_matches(',')), 1) }.into_bytes();
        }
        14 => {
            // serde's other form of a struct: the values in order.
            let o: Value = serde_json::from_slice(&v).unwrap();
            let mut a = vec![o["rp_id"].clone(), o["credential_id"].clone(), o["user_handle"].clone(), o["user_name"].clone(), json!(""), o["private_key"].clone(), o["created_at"].clone()];
            match r.upto(3) {
                0 => {
                    a.pop();
                }
                1 => a.push(json!(0)),
                2 => a.truncate(r.upto(6) as usize),
                _ => {}
            }
            v = serde_json::to_vec(&a).unwrap();
        }
        _ => {
            // Numbers serde reads or refuses for a u64.
            let s = String::from_utf8(v).unwrap();
            let Some(at) = s.rfind("\"created_at\":") else { return s.into_bytes() };
            let n = *r.pick(&["18446744073709551615", "18446744073709551616", "-0", "0.0", "1e2", "01", "1E0", " 7 ", "\"7\"", "7.", "-1", "0x7", "+7", "007", "1e", ""]);
            v = format!("{}\"created_at\":{n}}}", &s[..at]).into_bytes();
        }
    }
    v
}

fn key_edge(r: &mut Rng) -> Vec<u8> {
    const N: &str = "ffffffff00000000ffffffffffffffffbce6faada7179e84f3b9cac2fc632551";
    let n = hex::decode(N).unwrap();
    match r.upto(9) {
        0 => vec![0; r.upto(40) as usize],
        1 => n,
        2 => {
            let mut k = n;
            k[31] -= 1;
            k
        }
        3 => {
            let mut k = n;
            k[31] += 1;
            k
        }
        4 => vec![0xff; r.upto(40) as usize],
        5 => {
            // n without its first bytes: below n once read with zeros in front.
            n[r.upto(9) as usize..].to_vec()
        }
        6 => {
            let mut k = vec![0; 32];
            k[31] = r.upto(2) as u8;
            k
        }
        _ => {
            let len = r.upto(40) as usize;
            r.bytes(len)
        }
    }
}

/// 100,000 inputs that are wrong or at a limit, each answered the same:
/// rpIds in every form, user handles and hashes of every length, credential
/// ids at WebAuthn's limit, private keys that are no key, damaged JSON of a
/// passkey and of the entries a list is made from.
#[test]
fn malformed() {
    let mut run = Run::new("malformed", 0x33, 100_000);
    for i in run.first..run.first + run.cases {
        let mut r = run.rng(i);
        match r.upto(19) {
            0..=5 => {
                // create with an rpId and a user handle of any kind.
                let rp = hostish(&mut r);
                let n = *r.pick(&[0usize, 0, 1, 16, 63, 64, 65, 65, 66, 200]);
                let handle = r.bytes(n);
                let random = r.bytes(160);
                let user = person(&mut r);
                let (rj, used) = rust::create(&rp, &handle, &user, "", 3, &random);
                run.same(i, "create: rpId or user handle that may be refused", &blood::create(&rp, &handle, &user, "", 3, &random[..used]), &rj);
                if rj.is_err() {
                    run.check(i, "create: refused before any random byte", used == 0);
                }
            }
            6..=9 => {
                // A stored passkey whose key, id or hash is at a limit.
                let mut j = made(&mut r);
                if r.chance(2) {
                    j = with(&j, "private_key", json!(hex::encode(key_edge(&mut r))));
                }
                if r.chance(2) {
                    let n = *r.pick(&[0usize, 0, 1, 16, 255, 256, 1022, 1023, 1024, 1025, 2000, 70000]);
                    j = with(&j, "credential_id", json!(hex::encode(r.bytes(n))));
                }
                if r.chance(4) {
                    j = with(&j, "rp_id", json!(hostish(&mut r)));
                }
                let hn = *r.pick(&[32usize, 32, 0, 1, 31, 33, 64]);
                let hash = r.bytes(hn);
                run.same(i, "register: key, id, hash at limits", &blood::register(&j, &hash), &rust::register(&j, &hash));
                run.same(i, "assert: key, id, hash at limits", &blood::assert(&j, &hash), &rust::assert(&j, &hash));
                run.same(i, "public_key_cose: key at limits", &blood::public(COSE, &j), &rust::public(COSE, &j));
                run.same(i, "public_key_spki: key at limits", &blood::public(SPKI, &j), &rust::public(SPKI, &j));
            }
            10..=15 => {
                // Damaged JSON of a passkey.
                let whole = made(&mut r);
                let mut j = damaged(&mut r, &whole);
                if r.chance(5) {
                    j = damaged(&mut r, &j);
                }
                let (b, rs) = (blood::json(&j), rust::json(&j));
                if run.same(i, "passkey JSON damaged: read and written again", &b, &rs) && rs.is_ok() {
                    run.count("  of them still read");
                    let hash = r.bytes(32);
                    run.same(i, "assert after damaged JSON", &blood::assert(&j, &hash), &rust::assert(&j, &hash));
                    run.same(i, "register after damaged JSON", &blood::register(&j, &hash), &rust::register(&j, &hash));
                }
            }
            _ => {
                // A list of entries with one of them damaged.
                let mut es = entry_list(&mut r);
                let at = r.upto(es.len() as u64 - 1) as usize;
                es[at] = damaged_entry(&mut r, &es[at]);
                let src = list(&es);
                run.same(i, "identities of a damaged entry list", &blood::identities(&src), &rust::identities(&src));
                run.same(i, "folds of a damaged entry list", &blood::folds(&src, &rust::domains(&src)), &rust::folds(&src));
            }
        }
    }
    run.done();
}

/// What is between the quotes of a text that may be ill-formed: letters,
/// every escape, halves of surrogate pairs, bytes that are no UTF-8, control
/// characters, escapes that are none or cut short.
fn raw_text(r: &mut Rng) -> Vec<u8> {
    const FINE: &[&[u8]] = &[b"a", b"zz", b" ", b"\\n", b"\\\"", b"\\\\", b"\\/", b"\\b", b"\\f", b"\\r", b"\\t", b"\\u00e9", b"\\uD83D\\uDD11", b"\xc3\xa9", b"\xf0\x9f\x94\x91", b"\x7f", b"0123456789abcdefghij"];
    const UNUSABLE: &[&[u8]] = &[b"\xef", b"\xff", b"\x80", b"\xc3", b"\xc0\xaf", b"\xed\xa0\x80", b"\xf4\x90\x80\x80", b"\xf0\x9f\x94", b"\\ud800", b"\\uDC00", b"\\udc00\\ud800", b"\\ud800x"];
    const NO_TEXT: &[&[u8]] = &[b"\n", b"\0", b"\x1f", b"\\x", b"\\u12", b"\\u12g4", b"\\U0041", b"\\", b"\"", b"\\\xff", b"\\u\xff\xff\xff\xff"];
    let mut t = Vec::new();
    for _ in 0..r.upto(5) {
        let from = if r.chance(12) { NO_TEXT } else if r.chance(3) { UNUSABLE } else { FINE };
        t.extend_from_slice(r.pick(from));
    }
    t
}

fn quoted(t: &[u8]) -> Vec<u8> {
    [b"\"", t, b"\""].concat()
}

fn raw_value(r: &mut Rng, depth: u32) -> Vec<u8> {
    match r.upto(if depth == 0 { 4 } else { 8 }) {
        0..=3 => quoted(&raw_text(r)),
        4 => r.pick(&[&b"null"[..], b"1", b"-0", b"1e999", b"true"]).to_vec(),
        5..=6 => {
            let items: Vec<Vec<u8>> = (0..r.upto(3)).map(|_| raw_value(r, depth - 1)).collect();
            [b"[", items.join(&b","[..]).as_slice(), b"]"].concat()
        }
        _ => {
            let items: Vec<Vec<u8>> = (0..r.upto(3)).map(|_| [quoted(&raw_text(r)), raw_value(r, depth - 1)].join(&b":"[..])).collect();
            [b"{", items.join(&b","[..]).as_slice(), b"}"].concat()
        }
    }
}

/// `j` (an object with members) with one more member, first or last.
fn one_more(r: &mut Rng, j: &[u8], name: &[u8], value: &[u8]) -> Vec<u8> {
    let member = [quoted(name), value.to_vec()].join(&b":"[..]);
    if r.chance(2) {
        [b"{", &member[..], b",", &j[1..]].concat()
    } else {
        [&j[..j.len() - 1], b",", &member[..], b"}"].concat()
    }
}

/// 200,000 members serde only passes over, or that it uses, whose texts and
/// names may be ill-formed (case 85670 of `malformed` was the one such case
/// there): in a passkey, and in an entry and the passkey it carries.
#[test]
fn passed_over() {
    let mut run = Run::new("passed over", 0x77, 200_000);
    for i in run.first..run.first + run.cases {
        let mut r = run.rng(i);
        let name = match r.upto(9) {
            0 => raw_text(&mut r),
            1 => b"user_display_name".to_vec(),
            2 => b"user_display_nam\\u0065".to_vec(),
            _ => b"zz".to_vec(),
        };
        let value = raw_value(&mut r, 3);
        let p: Value = json!({"rp_id": "a.com", "credential_id": "00", "user_handle": "01", "user_name": "jo", "private_key": "", "created_at": 1});
        let ill = std::str::from_utf8(&value).is_err();
        let more = one_more(&mut r, &serde_json::to_vec(&p).unwrap(), &name, &value);
        let rs = rust::json(&more);
        run.same(i, "passkey with one more member", &blood::json(&more), &rs);
        if rs.is_ok() {
            run.count("  of them read");
            if ill {
                run.count("  of them read, not UTF-8");
            }
        }
        // An entry with it, and an entry whose passkey has it.
        let e = br#"{"id":"a","host":"a.com","username":"jo","password":"","notes":"","quick":true,"updated_at":1}"#;
        let src = if r.chance(2) { list(&[one_more(&mut r, e, &name, &value)]) } else { list(&[one_more(&mut r, e, b"passkey", &more)]) };
        let rs = rust::identities(&src);
        run.same(i, "identities of an entry with one more member", &blood::identities(&src), &rs);
        if rs.is_ok() && ill {
            run.count("  of them read, not UTF-8 (entry)");
        }
    }
    run.done();
}

const HOSTS: &[&str] = &[
    "example.com", "www.example.com", "login.example.com", "Example.COM", "example.com.", "example.com..", " example.com ", "acme.okta.com",
    "okta.com", "www.okta.com", "other.okta.com", "OKTA.com", "bank.co.uk", "login.bank.co.uk", "www.bank.co.uk", "localhost", "10.0.0.1", "10.0.0.01",
    "127.1", "[::1]", "::1", "nas.01", "", "exa mple.com", "foo.amazonaws.com", "s3.amazonaws.com", "amazonaws.com", "www.amazonaws.com",
    "a.blogspot.com", "blogspot.com", "com", "co.uk", "www.com", "a.b.example.com", "example.org", "256.1.1.1", "0x7f.1",
];
const USERS: &[&str] = &["jo", "Jo", "JO", "amy", "", "jo@example.com", "JO@EXAMPLE.COM", "j\u{f6}", "J\u{d6}", " jo"];

fn entry(r: &mut Rng) -> Value {
    let id = if r.chance(4) { (*r.pick(&["a", "b", "c", "A", "", "aa"])).to_owned() } else { hex::encode(r.bytes(4)) };
    let mut e = json!({
        "id": id, "host": *r.pick(HOSTS), "username": *r.pick(USERS), "password": if r.chance(2) { "pw" } else { "" },
        "notes": "", "quick": !r.chance(4), "updated_at": r.upto(9), "created_at": r.upto(3),
    });
    if r.chance(8) {
        e["deleted"] = json!(true);
    }
    if r.chance(8) {
        e["retired_at"] = json!(r.upto(2));
    }
    if r.chance(10) {
        e["totp"] = json!({"secret": "JBSWY3DPEHPK3PXP", "issuer": "", "account": "", "digits": 6, "period": 30});
    }
    if r.chance(12) {
        e["item"] = json!({"kind": "note"});
    }
    if r.chance(12) {
        e["file"] = json!({"label": "", "name": "a", "mime": "", "size": 1, "blob": "00", "key": "00"});
    }
    if r.chance(2) {
        // A passkey as stored: its rpId is whatever a version wrote.
        let (rp, user) = if r.chance(3) { (hostish(r), person(r)) } else { ((*r.pick(HOSTS)).to_owned(), (*r.pick(USERS)).to_owned()) };
        let n = *r.pick(&[0usize, 1, 2, 16]);
        let id = if r.chance(2) { vec![7u8; n] } else { r.bytes(n) };
        let hn = r.upto(3) as usize;
        let key = r.bytes(32);
        e["passkey"] = json!({
            "rp_id": rp, "credential_id": hex::encode(id), "user_handle": hex::encode(r.bytes(hn)), "user_name": user,
            "private_key": hex::encode(key), "created_at": r.upto(5),
        });
        if r.chance(2) {
            e["host"] = e["passkey"]["rp_id"].clone();
            e["username"] = e["passkey"]["user_name"].clone();
            e["password"] = json!("");
        }
    }
    e
}

fn entry_list(r: &mut Rng) -> Vec<Vec<u8>> {
    (0..1 + r.upto(24)).map(|_| serde_json::to_vec(&entry(r)).unwrap()).collect()
}

fn damaged_entry(r: &mut Rng, j: &[u8]) -> Vec<u8> {
    let mut v = j.to_vec();
    match r.upto(5) {
        0 => {
            let at = r.upto(v.len() as u64 - 1) as usize;
            v[at] = r.u64() as u8;
        }
        1 => {
            let at = r.upto(v.len() as u64 - 1) as usize;
            v.remove(at);
        }
        2 => v.truncate(r.upto(v.len() as u64) as usize),
        3 => {
            let mut o: Value = serde_json::from_slice(&v).unwrap();
            let member = *r.pick(&["id", "host", "username", "password", "quick", "updated_at", "created_at", "passkey", "deleted", "retired_at"]);
            if r.chance(2) {
                o.as_object_mut().unwrap().remove(member);
            } else {
                o[member] = r.pick(&[json!(null), json!(1), json!("x"), json!(true), json!({}), json!([]), json!(-1), json!(1.5)]).clone();
            }
            v = serde_json::to_vec(&o).unwrap();
        }
        _ => {
            let mut o: Value = serde_json::from_slice(&v).unwrap();
            if o.get("passkey").is_some() {
                let p = serde_json::to_vec(&o["passkey"]).unwrap();
                o["passkey"] = serde_json::from_slice(&damaged(r, &p)).unwrap_or(json!("broken"));
            } else {
                o["passkey"] = json!({"rp_id": 1});
            }
            v = serde_json::to_vec(&o).unwrap();
        }
    }
    v
}

/// pick, identities and folds over random lists drawn from few hosts, names
/// and ids, so that passkeys meet logins, ties happen and order matters.
#[test]
fn lists() {
    let mut run = Run::new("lists", 0x44, 20_000);
    for i in run.first..run.first + run.cases {
        let mut r = run.rng(i);
        let es = entry_list(&mut r);
        let src = list(&es);
        let ri = rust::identities(&src);
        assert!(ri.is_ok(), "the generator's entries are entries");
        run.same(i, "identities", &blood::identities(&src), &ri);
        if ri.as_ref().unwrap().len() > 4 {
            run.count("  identities: lists with at least one listed");
        }
        let rf = rust::folds(&src);
        run.same(i, "folds", &blood::folds(&src, &rust::domains(&src)), &rf);
        if rf.as_ref().unwrap().len() > 4 {
            run.count("  folds: lists with at least one fold");
        }
        // pick: the passkeys of the list, an rpId, an allow list.
        let mut keys = Vec::new();
        let mut ids = Vec::new();
        for e in &es {
            let v: Value = serde_json::from_slice(e).unwrap();
            if let Some(p) = v.get("passkey") {
                keys.push(serde_json::to_vec(p).unwrap());
                ids.push(hex::decode(p["credential_id"].as_str().unwrap()).unwrap());
            }
        }
        let rp = if r.chance(4) || keys.is_empty() {
            hostish(&mut r)
        } else {
            let v: Value = serde_json::from_slice(r.pick(&keys)).unwrap();
            let rp = v["rp_id"].as_str().unwrap().to_owned();
            match r.upto(3) {
                0 => rp.to_uppercase(),
                1 => format!(" {rp}."),
                _ => rp,
            }
        };
        let mut allow: Vec<Vec<u8>> = Vec::new();
        while !ids.is_empty() && r.chance(2) && allow.len() < 4 {
            allow.push(if r.chance(5) { r.bytes(16) } else { r.pick(&ids).clone() });
        }
        let (keys, allow) = (list(&keys), list(&allow));
        let rp_out = rust::pick(&keys, &rp, &allow);
        run.same(i, "pick", &blood::pick(&keys, &rp, &allow), &rp_out);
        if rp_out.as_ref().unwrap().len() > 4 {
            run.count("  pick: with at least one picked");
        }
    }
    run.done();
}

/// 20,000 lists made of ties: logins and passkeys of one site and one user,
/// so that which login a passkey is shown with, and the order of identities,
/// hang on the last rules (the rpId itself, then the oldest, then the lowest
/// id; rpId, then user name, then credential id, then the order given).
/// `lists` alone did not notice when "the oldest" was taken out.
#[test]
fn ties() {
    let mut run = Run::new("ties", 0x88, 20_000);
    const SAME_SITE: &[&str] = &["example.com", "www.example.com", "login.example.com", "Example.COM", " example.com "];
    for i in run.first..run.first + run.cases {
        let mut r = run.rng(i);
        let id = |r: &mut Rng| (*r.pick(&["a", "b", "c", "B", "aa", "ab", ""])).to_owned();
        let es: Vec<Vec<u8>> = (0..2 + r.upto(8))
            .map(|_| {
                let mut e = json!({"id": id(&mut r), "host": *r.pick(SAME_SITE), "username": *r.pick(&["jo", "Jo"]), "password": "pw", "notes": "",
                    "quick": true, "updated_at": 1, "created_at": r.upto(2)});
                if r.chance(3) {
                    e["password"] = json!("");
                    e["passkey"] = json!({"rp_id": *r.pick(&["example.com", "login.example.com"]), "credential_id": *r.pick(&["00", "01", "0100"]),
                        "user_handle": hex::encode(r.bytes(4)), "user_name": *r.pick(&["jo", "Jo"]), "private_key": "", "created_at": 1});
                }
                serde_json::to_vec(&e).unwrap()
            })
            .collect();
        let src = list(&es);
        let rf = rust::folds(&src);
        run.same(i, "folds", &blood::folds(&src, &rust::domains(&src)), &rf);
        if rf.as_ref().unwrap().len() > 4 {
            run.count("  folds: lists with at least one fold");
        }
        run.same(i, "identities", &blood::identities(&src), &rust::identities(&src));
    }
    run.done();
}

/// base64url, client_data_json and check_rp_id (through `create`, which
/// stores its answer) on random input.
#[test]
fn texts() {
    let mut run = Run::new("texts", 0x55, 60_000);
    for i in run.first..run.first + run.cases {
        let mut r = run.rng(i);
        match r.upto(5) {
            0 => {
                let n = if r.chance(2) { r.upto(8) } else { r.upto(300) } as usize;
                let d = r.bytes(n);
                run.same(i, "base64url", &blood::text(BASE64URL, &d, &[], &[]), &rust::text(BASE64URL, &d, &[], &[]));
            }
            1 => {
                let kind = if r.chance(3) { person(&mut r) } else { (*r.pick(&["webauthn.get", "webauthn.create"])).to_owned() };
                let origin = match r.upto(3) {
                    0 => format!("https://{}", name(&mut r)),
                    1 => format!("android:apk-key-hash:{}", String::from_utf8(rust::text(BASE64URL, &r.bytes(32), &[], &[]).unwrap()).unwrap()),
                    2 => person(&mut r),
                    _ => (0..r.upto(20)).map(|_| char::from_u32(r.upto(0x2100) as u32).unwrap_or('\u{fffd}')).collect(),
                };
                let n = r.upto(70) as usize;
                let c = r.bytes(n);
                run.same(i, "client_data_json", &blood::text(CLIENT_DATA, kind.as_bytes(), &c, origin.as_bytes()), &rust::text(CLIENT_DATA, kind.as_bytes(), &c, origin.as_bytes()));
            }
            _ => {
                let rp = hostish(&mut r);
                let rr = rust::text(RP_ID, rp.as_bytes(), &[], &[]);
                if rr.is_ok() {
                    run.count("  rpIds taken");
                }
                run.same(i, "check_rp_id", &blood::text(RP_ID, rp.as_bytes(), &[], &[]), &rr);
            }
        }
    }
    run.done();
}

/// The CBOR writer against ciborium's: integers over all of i64 and at every
/// change of head, byte strings and texts with lengths at 23/24, 255/256
/// and 65535/65536.
#[test]
fn cbor_against_ciborium() {
    let mut run = Run::new("cbor", 0x66, 20_000);
    let enc = |v: ciborium::Value| -> Out {
        let mut b = Vec::new();
        ciborium::into_writer(&v, &mut b).unwrap();
        Ok(b)
    };
    let mut edges: Vec<i64> = vec![i64::MIN, i64::MAX, 0, -1];
    for p in [23i64, 24, 255, 256, 65535, 65536, 0xffff_ffff, 0x1_0000_0000] {
        edges.extend_from_slice(&[p - 1, p, p + 1, -p, -p - 1, -p - 2]);
    }
    for i in run.first..run.first + run.cases {
        let mut r = run.rng(i);
        let n = if (i as usize) < edges.len() { edges[i as usize] } else { (r.u64() as i64) >> r.upto(63) };
        run.same(i, "integer", &blood::cbor(0, n, &[]), &enc(ciborium::Value::Integer(n.into())));
        if i % 20 == 0 {
            let len = *r.pick(&[0usize, 1, 22, 23, 24, 25, 254, 255, 256, 257, 65534, 65535, 65536, 65537]) + r.upto(1) as usize;
            let d = r.bytes(len);
            run.same(i, "byte string", &blood::cbor(2, 0, &d), &enc(ciborium::Value::Bytes(d.clone())));
            let t: String = d.iter().map(|b| (b'a' + b % 26) as char).collect();
            run.same(i, "text", &blood::cbor(3, 0, t.as_bytes()), &enc(ciborium::Value::Text(t.clone())));
            let pairs = r.upto(23);
            let m = ciborium::Value::Map((0..pairs).map(|k| (ciborium::Value::Integer(k.into()), ciborium::Value::Null)).collect());
            let whole = enc(m).unwrap();
            run.same(i, "map head", &blood::cbor(5, pairs as i64, &[]), &Ok(whole[..1].to_vec()));
        }
    }
    run.done();
}

//! blood/quick against vulti-core's quick.rs, on random, edge and damaged
//! cases. Every case comes from (VQ_SEED, its number) alone, so a failure
//! replays:
//!     VQ_SEED=<seed> VQ_FIRST=<case> VQ_CASES=1 cargo test --offline --locked --test differential <test>
//! VQ_PERCENT scales every count (100: the counts of the report), VQ_THREADS
//! says how many threads one test uses.
//!
//! Both sides answer with bytes or a refusal code, and with how many random
//! bytes they took; the answers must be the same, refusals included. What is
//! printed of a difference is lengths and codes, never bytes.

use std::collections::BTreeMap;
use vq_quick::*;
use vulti_core::vault::Credential;

fn env(name: &str, default: u64) -> u64 {
    std::env::var(name).map_or(default, |v| {
        v.strip_prefix("0x").map_or_else(|| v.parse().expect(name), |h| u64::from_str_radix(h, 16).expect(name))
    })
}

const SEED: u64 = 0x5651_2d51_5549_434b;

#[derive(Default)]
struct Tally {
    case: u64,
    compared: u64,
    wrong: u64,
    bad: Vec<String>,
    notes: BTreeMap<String, u64>,
}

impl Tally {
    fn note(&mut self, what: impl Into<String>) {
        *self.notes.entry(what.into()).or_default() += 1;
    }
    fn fail(&mut self, what: &str, detail: String) {
        self.wrong += 1;
        if self.bad.len() < 12 {
            self.bad.push(format!("case {}: {what}: {detail}", self.case));
        }
    }
    fn must(&mut self, what: &str, ok: bool) {
        self.compared += 1;
        if !ok {
            self.fail(what, "does not hold".into());
        }
    }
    /// The same value or the same refusal, noted under `what`.
    fn same<T: PartialEq + Size>(&mut self, what: &str, b: &Result<T, i64>, r: &Result<T, i64>) {
        self.compared += 1;
        self.note(match r {
            Ok(_) => format!("{what}:ok"),
            Err(c) => format!("{what}:e{}", -c),
        });
        if b != r {
            let show = |v: &Result<T, i64>| match v {
                Ok(v) => format!("ok({})", v.size()),
                Err(c) => format!("code {c}"),
            };
            self.fail(what, format!("blood {} / rust {}", show(b), show(r)));
        }
    }
}

/// How long an answer is, for the text of a failure.
trait Size {
    fn size(&self) -> String;
}
impl Size for Vec<u8> {
    fn size(&self) -> String {
        format!("{} bytes", self.len())
    }
}
impl Size for (u64, Vec<u8>) {
    fn size(&self) -> String {
        format!("took {}, {} bytes", self.0, self.1.len())
    }
}
impl Size for (u64, [u8; 32]) {
    fn size(&self) -> String {
        format!("took {}", self.0)
    }
}
impl Size for (String, [u8; 32]) {
    fn size(&self) -> String {
        "a slot".into()
    }
}
impl Size for String {
    fn size(&self) -> String {
        format!("{} bytes", self.len())
    }
}
impl Size for bool {
    fn size(&self) -> String {
        self.to_string()
    }
}

/// `cases` cases (a percentage of them) over the threads.
fn run(name: &str, cases: u64, f: impl Fn(&mut Gen, &mut Tally) + Sync) {
    let seed = env("VQ_SEED", SEED);
    let salt = name.bytes().fold(7u64, |h, b| h.wrapping_mul(0x100_0000_01b3) ^ u64::from(b));
    let first = env("VQ_FIRST", 0);
    let cases = env("VQ_CASES", (cases * env("VQ_PERCENT", 100)).div_ceil(100));
    let threads = env("VQ_THREADS", 4);
    let begun = std::time::Instant::now();
    let mut all = Tally::default();
    std::thread::scope(|s| {
        let hands: Vec<_> = (0..threads)
            .map(|t| {
                let f = &f;
                s.spawn(move || {
                    let mut tally = Tally::default();
                    for i in (first + t..first + cases).step_by(threads as usize) {
                        let mut g = Gen(Gen(seed ^ salt ^ i.wrapping_mul(0xd6e8_feb8_6659_fd93)).next());
                        tally.case = i;
                        f(&mut g, &mut tally);
                    }
                    tally
                })
            })
            .collect();
        for h in hands {
            let t = h.join().expect("a thread");
            all.compared += t.compared;
            all.wrong += t.wrong;
            all.bad.extend(t.bad);
            for (k, n) in t.notes {
                *all.notes.entry(k).or_default() += n;
            }
        }
    });
    let notes: Vec<String> = all.notes.iter().map(|(k, n)| format!("{k}={n}")).collect();
    println!(
        "{name}: cases={cases} compared={} mismatches={} seed={seed:#x} first={first} seconds={}\n    {}",
        all.compared,
        all.wrong,
        begun.elapsed().as_secs(),
        notes.join(" ")
    );
    for b in &all.bad {
        println!("  MISMATCH {b}");
    }
    assert_eq!(all.wrong, 0, "{name}: {} mismatches", all.wrong);
}

/// One call on both sides, which must answer the same.
#[allow(clippy::too_many_arguments)]
fn both(t: &mut Tally, what: &str, op: i64, dev: Dev, store: &[u8], a: &[u8], b: &[u8], c: &[u8], random: &[u8]) -> Answer {
    let r = rust::call(op, dev, store, a, b, c, random);
    let bl = blood::call(op, dev, store, a, b, c, random);
    t.same(what, &bl, &r);
    r
}

const NONE: &[u8] = b"";
const H2C_DST: &[u8] = b"vulti/quick/v1/P256_XMD:SHA-256_SSWU_RO_";
/// The group order, big-endian.
const ORDER: &str = "ffffffff00000000ffffffffffffffffbce6faada7179e84f3b9cac2fc632551";

/// The order plus `off` (small).
fn near_order(off: i64) -> Vec<u8> {
    let mut b = hex::decode(ORDER).unwrap();
    let low = u64::from_be_bytes(b[24..].try_into().unwrap()).wrapping_add_signed(off);
    b[24..].copy_from_slice(&low.to_be_bytes());
    b
}

/// A key's 32 bytes, edges among them.
fn key_bytes(g: &mut Gen) -> Vec<u8> {
    match g.below(12) {
        0 => vec![0; 32],
        1 => vec![0xff; 32],
        2 => { let n = g.below(7) as i64 - 3; near_order(n) }
        3 => { let mut k = vec![0; 32]; k[31] = g.next() as u8; k }
        4 => { let n = g.below(70); g.bytes(n) }
        _ => g.bytes(32),
    }
}

// ------------------------------------------------------------------- keys

#[test]
fn a_keys() {
    use p256::elliptic_curve::sec1::ToSec1Point;
    run("keys", 20_000, |g, t| {
        // generate: refused blocks first, and streams that run dry.
        let mut stream = Vec::new();
        for _ in 0..g.below(3) {
            stream.extend(match g.below(3) { 0 => vec![0xff; 32], 1 => near_order(0), _ => near_order(5) });
        }
        stream.extend(match g.below(6) { 0 => vec![0; 32], 1 => near_order(-1), _ => g.bytes(32) });
        let more = g.below(40);
        stream.extend(g.bytes(more));
        if g.chance(10) {
            let n = g.below(stream.len());
            stream.truncate(n);
        }
        t.same("generate", &blood::key_generate(&stream), &rust::key_generate(&stream));
        // from_bytes, to_bytes, both forms of the public key, ECDH.
        let k = key_bytes(g);
        for (what, name) in [(1, "from_bytes"), (2, "compressed"), (3, "uncompressed")] {
            t.same(name, &blood::key(what, &k, NONE), &rust::key(what, &k, NONE));
        }
        let other = SoftKey::from_bytes(g.key()).unwrap().public_key().unwrap();
        let mut peer = other.to_sec1_point(g.chance(50)).as_bytes().to_vec();
        match g.below(8) {
            0 => { let at = g.below(peer.len()); peer[at] ^= 1 << g.below(8); }
            1 => { let n = g.below(peer.len() + 1); peer.truncate(n); }
            2 => peer.push(0),
            3 => peer[0] = g.next() as u8 & 7,
            4 => peer = vec![0; [1, 33, 65][g.below(3)]],
            5 => { let n = g.below(70); peer = g.bytes(n); }
            _ => {}
        }
        t.same("ecdh", &blood::key(4, &k, &peer), &rust::key(4, &k, &peer));
    });
}

use vulti_core::quick::SoftwareDeviceKey as SoftKey;

// ------------------------------------------------------------- blind slots

#[test]
fn b_blind_slot() {
    run("blind_slot", 20_000, |g, t| {
        let mut part = |max: usize| { let n = g.below(max + 1); g.bytes(n) };
        let (input, mut dst, tag, key) = (part(300), part(60), part(90), part(90));
        if g.chance(10) {
            let n = 250 + g.below(12);
            dst = g.bytes(n);
        }
        if g.chance(50) { dst = H2C_DST.to_vec(); }
        let k = if g.chance(3) { [0; 32] } else { g.key() };
        let bad = [MALFORMED, BAD_HOST, BAD_PASSKEY][g.below(3)];
        t.same(
            "blind_slot",
            &blood::blind_slot(Dev::Soft(&k), &input, &dst, &tag, &key, bad),
            &rust::blind(Dev::Soft(&k), &input, &dst, &tag, &key, bad),
        );
    });
}

// ------------------------------------------------------ characters and names

/// quick.rs's `name_key`, which is private: TRANSCRIBED, on the module's own
/// `normalize_host`.
fn name_key(input: &str) -> String {
    let collapsed = input.trim().to_lowercase().split_whitespace().collect::<Vec<_>>().join(" ");
    if collapsed.contains(' ') {
        return collapsed;
    }
    vulti_core::quick::normalize_host(collapsed.trim_end_matches('.')).unwrap_or(collapsed)
}

/// Every character there is.
#[test]
fn c_characters() {
    run("characters", 0x11_0000, |_, t| {
        let Some(c) = char::from_u32(t.case as u32) else { return };
        t.same("alphanumeric", &blood::char_is(1, c), &Ok(c.is_alphanumeric()));
        t.same("whitespace", &blood::char_is(2, c), &Ok(c.is_whitespace()));
        t.same("whitespace_sites", &blood::char_is(3, c), &Ok(c.is_whitespace()));
        let s = format!("A{c} {c}{c}Z");
        t.same("lowercase", &blood::text(1, &s), &Ok(s.to_lowercase()));
        let s = format!("{c}a{c}");
        t.same("trim", &blood::text(3, &s), &Ok(s.trim().to_owned()));
    });
}

#[test]
fn d_hosts() {
    run("hosts", 500_000, |g, t| {
        let mut h = make::host(g);
        if g.chance(20) {
            h = address(g);
        }
        if g.chance(10) {
            // A character changed for another of an address's.
            let mut c: Vec<char> = h.chars().collect();
            if !c.is_empty() {
                let at = g.below(c.len());
                c[at] = g.pick::<str>(&[".", ":", "0", "x", "f", "F", "-", "[", "]", " ", "9", "é"]).chars().next().unwrap();
            }
            h = c.into_iter().collect();
        }
        let zero = Dev::Soft(&[0; 32]);
        both(t, "normalize_host", NORMALIZE_HOST, zero, NONE, h.as_bytes(), NONE, NONE, NONE).ok();
        both(t, "released_site", RELEASED_SITE, zero, NONE, h.as_bytes(), NONE, NONE, NONE).ok();
        t.same("name_key", &blood::text(2, &h), &Ok(name_key(&h)));
        let s = make::text(g, 12);
        t.same("name_key_text", &blood::text(2, &s), &Ok(name_key(&s)));
        t.same("lowercase", &blood::text(1, &s), &Ok(s.to_lowercase()));
    });
}

/// An IP address in one of its spellings, right or nearly so.
fn address(g: &mut Gen) -> String {
    if g.chance(40) {
        let n = 1 + g.below(5);
        let parts: Vec<String> = (0..n)
            .map(|_| {
                let v = match g.below(4) { 0 => g.next() >> g.below(64), 1 => g.below(70_000) as u64, _ => g.below(260) as u64 };
                match g.below(5) { 0 => format!("0x{v:x}"), 1 => format!("0{v:o}"), 2 => format!("0X{v:X}"), _ => v.to_string() }
            })
            .collect();
        return parts.join(".");
    }
    let mut groups: Vec<String> = (0..8)
        .map(|_| {
            let v = if g.chance(45) { 0 } else { g.next() as u16 };
            match g.below(8) { 0 => format!("{v:04x}"), 1 => format!("{v:X}"), 2 => format!("{v:05x}"), _ => format!("{v:x}") }
        })
        .collect();
    if g.chance(25) {
        groups.truncate(6);
        groups.push(format!("{}.{}.{}.{}", g.below(260), g.below(260), g.below(256), g.below(256)));
    }
    if g.chance(50) {
        let from = g.below(groups.len());
        let to = from + g.below(groups.len() - from + 1);
        groups.splice(from..to, [String::new()]);
    }
    let mut s = groups.join(":");
    if s.starts_with(':') && g.chance(90) { s.insert(0, ':'); }
    if s.ends_with(':') && g.chance(90) { s.push(':'); }
    if g.chance(30) { s = format!("[{s}]"); }
    s
}

// ------------------------------------------------------------ vault entries

struct Vault {
    entries: Vec<vulti_core::vault::Entry>,
    packed: Vec<u8>,
    recent: Vec<u8>,
}

fn vault(g: &mut Gen, most: usize) -> Vault {
    let n = g.below(most + 1);
    let entries: Vec<_> = (0..n).map(|i| make::entry(g, i)).collect();
    let recent: Vec<String> = (0..g.below(3)).map(|_| format!("id{}", g.below(n + 2))).collect();
    Vault { packed: make::packed(&entries), recent: make::packed_texts(&recent), entries }
}

/// The same for a rebuild: no code that a store may hold. Of a login with one the store says its whole host, which this pin
/// of the core does not know; those are in tests/released.rs.
fn vault_to_keep(g: &mut Gen, most: usize) -> Vault {
    let mut v = vault(g, most);
    for t in v.entries.iter_mut().filter_map(|e| e.totp.as_mut()) {
        t.piece = 0;
        t.alone = false;
    }
    v.packed = make::packed(&v.entries);
    v
}

#[test]
fn e_entries() {
    run("entries", 200_000, |g, t| {
        let v = vault(g, 6);
        let any = Dev::Soft(&[0; 32]);
        both(t, "key_operations", KEY_OPERATIONS, any, NONE, &v.packed, NONE, NONE, NONE).ok();
        for _ in 0..2 {
            let q = make::query(g, &v.entries);
            both(t, "find_ranked", FIND_IN_ENTRIES_RANKED, any, NONE, &v.packed, &v.recent, q.as_bytes(), NONE).ok();
            if let Ok((_, f)) = both(t, "find", FIND_IN_ENTRIES, any, NONE, &v.packed, NONE, q.as_bytes(), NONE) {
                if f != b"[]" { t.note("find:something"); }
            }
        }
        let item = make::item(g);
        both(t, "shared_item", SHARED_ITEM, any, NONE, &serde_json::to_vec(&item).unwrap(), NONE, NONE, NONE).ok();
    });
}

// --------------------------------------------------------- rebuild and read

/// Enough random bytes for any rebuild here.
fn random(g: &mut Gen, decoys: usize) -> Vec<u8> {
    let n = 24 * 220 + 328 * (decoys + 16);
    g.bytes(n)
}

#[test]
fn f_rebuild_and_read() {
    run("rebuild_and_read", 100_000, |g, t| {
        let v = vault_to_keep(g, 5);
        let k = g.key();
        let dev = Dev::Soft(&k);
        let decoys = if g.chance(80) { 0 } else { 1 + g.below(20) };
        let mut rnd = random(g, decoys);
        if g.chance(3) {
            let n = g.below(200);
            rnd.truncate(n);
        }
        let d = (decoys as u64).to_le_bytes();
        let ranked = g.chance(70);
        let (op, name, recent) = if ranked { (REBUILD_RANKED, "rebuild_ranked", &v.recent[..]) } else { (REBUILD, "rebuild", NONE) };
        // The same store, byte for byte: what one side wrote the other reads.
        let Ok((_, store)) = both(t, name, op, dev, NONE, &v.packed, recent, &d, &rnd) else { return };
        both(t, "store", STORE, dev, &store, NONE, NONE, NONE, NONE).ok();
        let q = make::query(g, &v.entries);
        for (op, name) in [(FIND_WITH_FILES, "find_with_files"), (FIND, "find"), (GET, "get")] {
            if let Ok((_, f)) = both(t, name, op, dev, &store, q.as_bytes(), NONE, NONE, NONE) {
                if f != b"[]" && f != b"null" { t.note(format!("{name}:something")); }
            }
        }
        if let Some(p) = v.entries.iter().find_map(|e| e.passkey.as_ref()) {
            let allow = allowed(g, &p.credential_id);
            if let Ok((_, f)) = both(t, "passkeys", PASSKEYS, dev, &store, p.rp_id.as_bytes(), &allow, NONE, NONE) {
                if f != b"[]" { t.note("passkeys:something"); }
            }
        }
        if g.chance(5) {
            let other = g.key();
            both(t, "another_key", FIND_WITH_FILES, Dev::Soft(&other), &store, q.as_bytes(), NONE, NONE, NONE).ok();
        }
    });
}

fn allowed(g: &mut Gen, id: &[u8]) -> Vec<u8> {
    match g.below(4) {
        0 | 1 => vec![],
        2 => make::packed_texts(&[&g.bytes(16)[..], id]),
        _ => { let n = g.below(20); make::packed_texts(&[g.bytes(n)]) }
    }
}

// ----------------------------------------------------------------- editing

#[test]
fn g_edits() {
    run("edits", 25_000, |g, t| {
        let k = if g.chance(1) { [0; 32] } else { g.key() };
        let dev = Dev::Soft(&k);
        // Few sites, so that the saves meet.
        let sites: Vec<String> = (0..2).map(|_| make::host(g)).chain(["github.com".into(), "github.io".into()]).collect();
        let mut store = b"{\"slots\":{}}".to_vec();
        if g.chance(30) {
            let v = vault(g, 3);
            let rnd = random(g, 0);
            if let Ok((_, s)) = rust::call(REBUILD, dev, NONE, &v.packed, NONE, &0u64.to_le_bytes(), &rnd) { store = s; }
        }
        for _ in 0..1 + g.below(6) {
            let host = sites[g.below(sites.len())].clone();
            let mut rnd = g.bytes(48 + 328 * 4);
            if g.chance(2) { let n = g.below(48); rnd.truncate(n); }
            let cred = |g: &mut Gen| match g.below(6) {
                0 => { let b = 256 * (1 + g.below(3)); let off = g.below(5) as isize - 2; make::at_boundary(g, b, off) }
                _ => make::credential(g),
            };
            let done = match g.below(8) {
                0 | 1 => {
                    let list: Vec<Credential> = (0..g.below(4)).map(|_| cred(g)).collect();
                    both(t, "put", PUT, dev, &store, host.as_bytes(), &serde_json::to_vec(&list).unwrap(), NONE, &rnd)
                }
                2..=4 => { let c = cred(g); both(t, "upsert", UPSERT, dev, &store, host.as_bytes(), &serde_json::to_vec(&c).unwrap(), NONE, &rnd) }
                5 | 6 => {
                    let c = cred(g);
                    let was = g.pick::<str>(&["kim", "jo", "", "a@b.c", "u"]);
                    both(t, "upsert_edit", UPSERT_EDIT, dev, &store, host.as_bytes(), &serde_json::to_vec(&c).unwrap(), was.as_bytes(), &rnd)
                }
                _ => both(t, "add_decoys", ADD_DECOYS, dev, &store, &(g.below(5) as u64).to_le_bytes(), NONE, NONE, &rnd),
            };
            if let Ok((_, s)) = done { store = s; }
        }
        for host in &sites[1..3] {
            both(t, "get", GET, dev, &store, host.as_bytes(), NONE, NONE, NONE).ok();
        }
        both(t, "find", FIND, dev, &store, b"github", NONE, NONE, NONE).ok();
        let allow = allowed(g, &[]);
        let rp = make::passkey(g).rp_id.clone();
        both(t, "passkeys", PASSKEYS, dev, &store, rp.as_bytes(), &allow, NONE, NONE).ok();
    });
}

// ---------------------------------------------------------- damaged content

/// Members and values that a reader may take differently.
const RAW: &[&[u8]] = &[
    b"null", b"true", b"false", b"0", b"-0", b"-1", b"01", b"1.0", b"1e2", b"1e999", b"-1e999", b"256", b"4294967296",
    b"18446744073709551615", b"18446744073709551616", b"1.", b".5", b"\"\"", b"\"x\"", b"\"\\u0041\"", b"\"\\ud800\"",
    b"\"\\ud83d\\udd11\"", b"\"\\udd11\"", b"\"\\x\"", b"\"\\u00g0\"", b"\"\xff\"", b"\"\xed\xa0\x80\"", b"\"\xc0\x80\"",
    b"\"\n\"", b"\"\\u0000\"", b"[]", b"{}", b"[1,]", b"{\"a\":1,}", b"[[[[]]]]", b"{\"a\":{\"a\":\"\\ud800\"}}",
    b"{\"\\ud800\":1}", b"\"zz\"", b"\"00FF\"", b"\"0\"", b"{\"Sha1\":null}", b"{\"Sha1\":{}}", b"\"Sha256\"", b"nul", b"NaN",
];

/// Damaged JSON: by bytes, by members, by whole shapes.
fn damage_json(g: &mut Gen, json: &[u8]) -> Vec<u8> {
    let mut v = json.to_vec();
    match g.below(12) {
        0 => { if !v.is_empty() { let at = g.below(v.len()); v[at] ^= 1 << g.below(8); } }
        1 => { if !v.is_empty() { let at = g.below(v.len()); v[at] = g.pick::<[u8]>(&[b"\"", b"\\", b"{", b"}", b"[", b"]", b",", b":", b"0", b" ", b"\xff", b"\0"])[0]; } }
        2 => { let n = g.below(v.len() + 1); v.truncate(n); }
        3 => { if !v.is_empty() { v.remove(g.below(v.len())); } }
        4 => { let at = g.below(v.len() + 1); let b = g.pick(RAW); v.splice(at..at, b.iter().copied()); }
        5 => { // white space, or what is none, at a place it may stand
            let at: Vec<usize> = (0..v.len()).filter(|i| matches!(v[*i], b',' | b':' | b'{' | b'[' | b'}' | b']')).collect();
            if !at.is_empty() { let i = at[g.below(at.len())] + 1; let b = g.pick::<[u8]>(&[b" ", b"\t\r\n", b"\x0b", b"\xc2\xa0", b"/**/"]); v.splice(i..i, b.iter().copied()); }
        }
        6..=8 => { // a member more, first in some object
            let at: Vec<usize> = (0..v.len()).filter(|i| v[*i] == b'{' && v.get(*i + 1) == Some(&b'"')).collect();
            if !at.is_empty() {
                let i = at[g.below(at.len())] + 1;
                let name = g.pick::<str>(&["zz", "username", "password", "totp", "notes", "recent", "home", "passkey", "host", "file", "card",
                    "item", "id", "file_ref", "slots", "v", "kind", "fields", "secret", "digits", "period", "algorithm", "piece", "alone",
                    "fixed", "issuer", "account", "holder", "number", "expiry", "size", "key", "blob", "\\u0068ost", "user\\u006eame"]);
                let mut m = format!("\"{name}\":").into_bytes();
                m.extend_from_slice(g.pick(RAW));
                m.push(b',');
                v.splice(i..i, m);
            }
        }
        9 => { // some value for another
            if let Ok(mut x) = serde_json::from_slice::<serde_json::Value>(&v) {
                swap_one(g, &mut x);
                v = serde_json::to_vec(&x).unwrap();
            }
        }
        10 => { // an object as the list of its values
            if let Ok(x) = serde_json::from_slice::<serde_json::Value>(&v) {
                let x = as_lists(g, x);
                v = serde_json::to_vec(&x).unwrap();
            }
        }
        _ => { // nested around serde's limit of 128
            let n = 120 + g.below(14);
            let deep = [b"{\"zz\":".to_vec(), vec![b'['; n], vec![b']'; n], b",".to_vec()].concat();
            if let Some(i) = v.iter().position(|b| *b == b'{') { v.splice(i..i + 1, deep); }
        }
    }
    v
}

fn swap_one(g: &mut Gen, x: &mut serde_json::Value) {
    use serde_json::{json, Value};
    let into = match x { Value::Array(a) => a.len(), Value::Object(o) => o.len(), _ => 0 };
    if into > 0 && g.chance(80) {
        let i = g.below(into);
        match x {
            Value::Array(a) => swap_one(g, &mut a[i]),
            Value::Object(o) => swap_one(g, o.values_mut().nth(i).unwrap()),
            _ => {}
        }
        return;
    }
    *x = [json!(null), json!(0), json!(1), json!(-1), json!(1.5), json!(255), json!(256), json!(true), json!(false), json!(""),
        json!("Sha1"), json!("00"), json!("0"), json!("AbCd"), json!([]), json!({}), json!([1]), json!({"a": "b"}), json!({"a": 1}),
        json!(u64::MAX), json!({"Sha512": null})][g.below(21)].clone();
}

fn as_lists(g: &mut Gen, x: serde_json::Value) -> serde_json::Value {
    use serde_json::Value;
    match x {
        Value::Array(a) => Value::Array(a.into_iter().map(|v| as_lists(g, v)).collect()),
        Value::Object(o) if g.chance(60) => {
            let mut l: Vec<Value> = o.into_iter().map(|(_, v)| v).collect();
            if g.chance(30) { l.pop(); }
            if g.chance(10) { l.push(Value::Null); }
            Value::Array(l)
        }
        Value::Object(o) => Value::Object(o.into_iter().map(|(k, v)| (k, as_lists(g, v))).collect()),
        v => v,
    }
}

/// Nonce, ciphertext, tag, opened: the padded plaintext.
fn open(key: &[u8; 32], blob: &str) -> Vec<u8> {
    use chacha20poly1305::aead::{Aead, KeyInit};
    use chacha20poly1305::{XChaCha20Poly1305, XNonce};
    let b = hex::decode(blob).unwrap();
    XChaCha20Poly1305::new(key.into()).decrypt(XNonce::from_slice(&b[..24]), &b[24..]).unwrap()
}

/// What `padded` makes of this JSON.
fn pad(json: &[u8]) -> Vec<u8> {
    let mut p = (json.len() as u32).to_be_bytes().to_vec();
    p.extend_from_slice(json);
    p.resize(p.len().div_ceil(256) * 256, 0);
    p
}

fn store_json(slots: &BTreeMap<String, String>) -> Vec<u8> {
    serde_json::to_vec(&serde_json::json!({"slots": slots, "v": 2})).unwrap()
}

/// Entries on two hosts of one name, for the tests that damage their slots.
fn small_vault(g: &mut Gen) -> Vault {
    let n = 1 + g.below(3);
    let mut entries: Vec<_> = (0..n).map(|i| make::entry(g, i)).collect();
    for e in &mut entries {
        if e.item.is_none() && e.file.is_none() {
            e.host = g.pick::<str>(&["github.com", "github.com", "github.io"]).to_string();
            if let Some(p) = &mut e.passkey { p.rp_id = "github.com".into(); }
        } else {
            if let Some(i) = &mut e.item { i.title = "github".into(); }
            if let Some(f) = &mut e.file { f.label = "GitHub".into(); }
        }
        (e.quick, e.deleted, e.retired_at) = (true, false, 0);
    }
    Vault { packed: make::packed(&entries), recent: vec![], entries }
}

/// Slots whose key is known, their content damaged before it is sealed.
#[test]
fn h_damaged_content() {
    run("damaged_content", 100_000, |g, t| {
        let k = g.key();
        let dev = Dev::Soft(&k);
        let soft = SoftKey::from_bytes(k).unwrap();
        let v = small_vault(g);
        let rnd = random(g, 0);
        let (_, s) = rust::call(REBUILD, dev, NONE, &v.packed, NONE, &0u64.to_le_bytes(), &rnd).unwrap();
        let s: serde_json::Value = serde_json::from_slice(&s).unwrap();
        let mut slots: BTreeMap<String, String> = serde_json::from_value(s["slots"].clone()).unwrap();
        let host = rust::host_slot(&soft, "github.com");
        let name = rust::blind_slot(&soft, b"name:github", H2C_DST, b"vulti/quick/tag/v1", b"vulti/quick/key/v1", OTHER).unwrap();
        let mut named = false;
        for (which, (tag, key)) in [&host, &name].into_iter().enumerate() {
            let Some(blob) = slots.get(tag) else { continue };
            let mut plain = open(key, blob);
            let len = u32::from_be_bytes(plain[..4].try_into().unwrap()) as usize;
            let mut json = plain[4..4 + len].to_vec();
            if g.chance(70) {
                for _ in 0..1 + g.below(2) { json = damage_json(g, &json); }
                plain = pad(&json);
            }
            if g.chance(25) {
                match g.below(4) {
                    0 => { let n = g.below(plain.len() + 1); plain.truncate(n); }
                    1 => { let n = g.below(6); plain.truncate(n); }
                    2 => { let n = [0, u32::MAX, u32::MAX - 3, plain.len() as u32 - 3, plain.len() as u32 - 4][g.below(5)]; plain[..4].copy_from_slice(&n.to_be_bytes()); }
                    _ => { let at = g.below(plain.len()); plain[at] ^= 1 << g.below(8); }
                }
            }
            let nonce: [u8; 24] = g.bytes(24).try_into().unwrap();
            slots.insert(tag.clone(), rust::seal(key, &nonce, &plain));
            named |= which == 1;
        }
        let store = store_json(&slots);
        both(t, "get", GET, dev, &store, b"github.com", NONE, NONE, NONE).ok();
        both(t, "passkeys", PASSKEYS, dev, &store, b"github.com", NONE, NONE, NONE).ok();
        if named { both(t, "find_with_files", FIND_WITH_FILES, dev, &store, b"github", NONE, NONE, NONE).ok(); }
        let c = serde_json::to_vec(&make::credential(g)).unwrap();
        both(t, "upsert_edit", UPSERT_EDIT, dev, &store, b"github.com", &c, b"kim", &g.bytes(48)).ok();
    });
}

/// Stores damaged as they lie: their JSON, a slot's hex, a slot's bytes.
#[test]
fn i_damaged_stores() {
    run("damaged_stores", 100_000, |g, t| {
        let k = g.key();
        let dev = Dev::Soft(&k);
        let v = small_vault(g);
        let rnd = random(g, 2);
        let decoys = g.below(2) as u64;
        let (_, s) = rust::call(REBUILD, dev, NONE, &v.packed, NONE, &decoys.to_le_bytes(), &rnd).unwrap();
        let parsed: serde_json::Value = serde_json::from_slice(&s).unwrap();
        let mut slots: BTreeMap<String, String> = serde_json::from_value(parsed["slots"].clone()).unwrap();
        let mut store = s;
        if g.chance(50) {
            for blob in slots.values_mut() {
                let mut b = blob.clone().into_bytes();
                match g.below(9) {
                    0 => { let n = g.below(b.len() + 1); b.truncate(n); }
                    1 => { let n = g.below(90); b.truncate(n); }
                    2 => b.push(b'0'),
                    3 => b.extend_from_slice(b"00"),
                    4 => { let at = g.below(b.len()); b[at] = if b[at] == b'0' { b'1' } else { b'0' }; }
                    5 => b.make_ascii_uppercase(),
                    6 => { let at = g.below(b.len()); b[at] = b"gG/:@` x"[g.below(8)]; }
                    7 => { let n = 2 * (24 + g.below(18)); b.truncate(n); }
                    _ => {}
                }
                *blob = String::from_utf8(b).unwrap();
            }
            store = store_json(&slots);
        } else {
            for _ in 0..1 + g.below(2) { store = damage_json(g, &store); }
        }
        both(t, "store", STORE, dev, &store, NONE, NONE, NONE, NONE).ok();
        both(t, "get", GET, dev, &store, b"github.com", NONE, NONE, NONE).ok();
        both(t, "find_with_files", FIND_WITH_FILES, dev, &store, b"github", NONE, NONE, NONE).ok();
        let c = serde_json::to_vec(&make::credential(g)).unwrap();
        both(t, "upsert", UPSERT, dev, &store, b"github.com", &c, NONE, &g.bytes(48)).ok();
    });
}

/// Entries, items and logins whose JSON is damaged: the same read or refused.
#[test]
fn j_damaged_arguments() {
    run("damaged_arguments", 200_000, |g, t| {
        let any = Dev::Soft(&[0; 32]);
        let id = g.below(9);
        let e = { let j = serde_json::to_vec(&make::entry(g, id)).unwrap(); damage_json(g, &j) };
        let packed = make::packed_texts(&[e]);
        both(t, "entry", FIND_IN_ENTRIES, any, NONE, &packed, NONE, b"card", NONE).ok();
        both(t, "entry_operations", KEY_OPERATIONS, any, NONE, &packed, NONE, NONE, NONE).ok();
        let i = { let j = serde_json::to_vec(&make::item(g)).unwrap(); damage_json(g, &j) };
        both(t, "item", SHARED_ITEM, any, NONE, &i, NONE, NONE, NONE).ok();
    });
}

// -------------------------------------------------------- the platform's key

/// A platform's key: asked as often by both sides, and its refusal of any
/// one operation comes out as the same error with the same count.
#[test]
fn k_platform_key() {
    run("platform_key", 10_000, |g, t| {
        let k = g.key();
        let v = vault_to_keep(g, 4);
        let rnd = random(g, 0);
        let mut store = b"{\"slots\":{}}".to_vec();
        let ask = |t: &mut Tally, fail_at: usize, what: &str, op: i64, store: &[u8], a: &[u8], b: &[u8], c: &[u8]| -> (Answer, usize) {
            platform(&k, fail_at);
            let r = rust::call(op, Dev::Platform, store, a, b, c, &rnd);
            let asked = platform_calls();
            platform(&k, fail_at);
            let bl = blood::call(op, Dev::Platform, store, a, b, c, &rnd);
            t.same(what, &bl, &r);
            t.must(&format!("{what}: operations"), platform_calls() == asked);
            (r, asked)
        };
        let none = 0u64.to_le_bytes();
        let (r, asked) = ask(t, 0, "rebuild", REBUILD, NONE, &v.packed, NONE, &none);
        t.must("key_operations is what a rebuild asks", vulti_core::quick::key_operations(&v.entries) == asked);
        if let Ok((_, s)) = r { store = s; }
        if asked > 0 {
            let at = 1 + g.below(asked);
            let _ = ask(t, at, "rebuild_refused", REBUILD, NONE, &v.packed, NONE, &none);
        }
        let host = make::host(g);
        let q = make::query(g, &v.entries);
        let c = serde_json::to_vec(&make::credential(g)).unwrap();
        for (what, op, a, b, x) in [
            ("get", GET, host.as_bytes(), NONE, NONE),
            ("find", FIND, q.as_bytes(), NONE, NONE),
            ("find_with_files", FIND_WITH_FILES, q.as_bytes(), NONE, NONE),
            ("passkeys", PASSKEYS, host.as_bytes(), NONE, NONE),
            ("put", PUT, host.as_bytes(), &b"[]"[..], NONE),
            ("upsert", UPSERT, host.as_bytes(), &c[..], NONE),
            ("upsert_edit", UPSERT_EDIT, host.as_bytes(), &c[..], &b"kim"[..]),
        ] {
            let at = g.below(4);
            let _ = ask(t, at, what, op, &store, a, b, x);
        }
    });
}

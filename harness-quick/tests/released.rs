//! blood/quick against the released 26.9 itself, in what the pinned core (3f6bfc16) does not know: `code_host`, the whole
//! host of a login with a code, and by it the code a member asks for; and against 26.7, which has no such member, both ways.
//!     cargo test --offline --locked --test released
//! VQ_PERCENT scales the counts. VQ_OLD_STORES: a file of stores that an older build of ours made, each line
//! `<key, hex> <store, JSON>`: each is read too.
//!
//! The sites of a shared hosting and some addresses are others' there (3f6bfc16's rules, which ours has): a case whose hosts
//! the two sides put under different sites is left out of all but `code_site`, and counted.

use serde_json::{json, Value};
use vq_quick::*;

const NONE: &[u8] = b"";
const USERS: [&str; 4] = ["kim", "jo", "", "a@b.c"];
/// `BadHost` or any other refusal: that it is one is compared, not which (the errors are another crate's).
type Got = Option<Vec<u8>>;

macro_rules! released {
    ($name:ident, $krate:ident) => {
        mod $name {
            use super::*;
            pub use $krate::quick::{normalize_host, DeviceKey, QuickStore, SoftwareDeviceKey};
            use $krate::vault::{Credential, Entry};

            pub fn rebuild(k: &[u8; 32], entries: &[vulti_core::vault::Entry], rnd: &[u8]) -> Got {
                let d = SoftwareDeviceKey::from_bytes(*k).unwrap();
                let list: Vec<Entry> = entries.iter().map(|e| serde_json::from_value(serde_json::to_value(e).unwrap()).unwrap()).collect();
                let s = QuickStore::rebuild(&d, &list, 0, &mut rust::Stream::of(rnd)).ok()?;
                Some(serde_json::to_vec(&s).unwrap())
            }
            pub fn get(k: &[u8; 32], store: &[u8], host: &str) -> Got {
                let (d, s) = open(k, store);
                Some(serde_json::to_vec(&s.get(&d, host).ok()?).unwrap())
            }
            pub fn find(k: &[u8; 32], store: &[u8], query: &str) -> Got {
                let (d, s) = open(k, store);
                let all = s.find(&d, query).ok()?;
                let all: Value = all.iter().map(|f| json!([f.site, f.username, f.password, f.totp, f.notes, f.recent])).collect();
                Some(serde_json::to_vec(&all).unwrap())
            }
            pub fn save(k: &[u8; 32], store: &[u8], host: &str, cred: &[u8], was: Option<&str>, rnd: &[u8]) -> Got {
                let (d, mut s) = open(k, store);
                let c: Credential = serde_json::from_slice(cred).unwrap();
                let rng = &mut rust::Stream::of(rnd);
                match was { Some(w) => s.upsert_edit(&d, host, w, c, rng), None => s.upsert(&d, host, c, rng) }.ok()?;
                Some(serde_json::to_vec(&s).unwrap())
            }
            pub fn open(k: &[u8; 32], store: &[u8]) -> (SoftwareDeviceKey, QuickStore) {
                let s: QuickStore = serde_json::from_slice(store).expect("the released app reads the store");
                assert!(serde_json::to_vec(&s).unwrap() == store, "the released app writes the same store again");
                (SoftwareDeviceKey::from_bytes(*k).unwrap(), s)
            }
        }
    };
}
released!(r269, v269);
released!(r267, v267);

fn code_269(k: &[u8; 32], store: &[u8], host: &str, user: &str) -> Got {
    let (d, s) = r269::open(k, store);
    Some(serde_json::to_vec(&s.code_for(&d, host, user).ok()?).unwrap())
}
fn ours(op: i64, k: &[u8; 32], store: &[u8], a: &str, b: &[u8], c: &[u8], rnd: &[u8]) -> Got {
    blood::call(op, Dev::Soft(k), store, a.as_bytes(), b, c, rnd).ok().map(|x| x.1)
}
fn our_rebuild(k: &[u8; 32], entries: &[vulti_core::vault::Entry], rnd: &[u8]) -> Vec<u8> {
    blood::call(REBUILD, Dev::Soft(k), NONE, &make::packed(entries), NONE, &0u64.to_le_bytes(), rnd).unwrap().1
}
fn our_find(k: &[u8; 32], store: &[u8], query: &str) -> Got {
    let all: Vec<Value> = serde_json::from_slice(&ours(FIND, k, store, query, NONE, NONE, NONE)?).unwrap();
    let all: Value = all.iter().map(|f| json!([f["site"], f["username"], f["password"], f["totp"], f["notes"], f["recent"]])).collect();
    Some(serde_json::to_vec(&all).unwrap())
}

/// Both put it under the same site, or both refuse it.
fn same_site(host: &str) -> bool {
    r269::normalize_host(host).ok().map(String::into_bytes) == ours(NORMALIZE_HOST, &[0; 32], NONE, host, NONE, NONE, NONE)
}
fn same_sites(entries: &[vulti_core::vault::Entry]) -> bool {
    // A login's own host may have more dots and spaces at its end with us than 26.9 takes.
    let own = |h: &str| same_site(h) && (r269::normalize_host(h).is_ok() || vulti_core::sites::site_of_login(h).is_none());
    entries.iter().all(|e| own(&e.host) && e.alt_hosts.iter().all(|h| same_site(h)) && e.passkey.as_ref().is_none_or(|p| same_site(&p.rp_id)))
}

/// A list of logins without `code_host`, and how many had one.
fn without(list: Got) -> (Option<Value>, usize) {
    let mut v: Option<Value> = list.map(|j| serde_json::from_slice(&j).unwrap());
    let mut n = 0;
    for c in v.iter_mut().filter_map(Value::as_array_mut).flatten() {
        n += usize::from(c.as_object_mut().unwrap().remove("code_host").is_some());
    }
    (v, n)
}

/// The code for each of a few asks, as 26.9 itself gives it from the same store. How many gave one.
fn codes(g: &mut Gen, k: &[u8; 32], store: &[u8], sites: &[String]) -> usize {
    let mut some = 0;
    for _ in 0..5 {
        let (asked, user) = (make::sided(g, sites), g.pick(&USERS).to_string());
        if !same_site(&asked) { continue }
        let (b, r) = (ours(CODE_FOR, k, store, &asked, user.as_bytes(), NONE, NONE), code_269(k, store, &asked, &user));
        assert!(b == r, "another code for the ask of a member");
        some += usize::from(r.is_some_and(|x| x != b"null"));
    }
    some
}

fn cases(n: u64) -> u64 { (n * std::env::var("VQ_PERCENT").map_or(100, |v| v.parse::<u64>().unwrap())).div_ceil(100) }
fn gen(salt: u64, i: u64) -> Gen { Gen(Gen(salt ^ i.wrapping_mul(0xd6e8_feb8_6659_fd93)).next()) }
fn sites(g: &mut Gen) -> Vec<String> { vec![make::host(g), "google.com".into()] }

#[test]
fn a_which_login_an_ask_is_for() {
    let (n, mut one) = (cases(300_000), 0);
    for i in 0..n {
        let mut g = gen(0xa1, i);
        let s = sites(&mut g);
        let hosts: Vec<String> = (0..g.below(5)).map(|_| make::sided(&mut g, &s)).collect();
        let asked = make::sided(&mut g, &s);
        let r = v269::quick::code_site(&hosts, &asked).map_or(0, |i| i as u64 + 1);
        let b = ours(CODE_SITE, &[0; 32], NONE, &asked, &make::packed_texts(&hosts), NONE, NONE).unwrap();
        assert!(b == r.to_le_bytes(), "case {i}: ours {b:?}, 26.9's {r}");
        one += u64::from(r > 0);
    }
    println!("code_site: cases={n} differences=0, a login in {one}");
    assert!(one > n / 10 && one < n);
}

#[test]
fn b_the_store_of_26_9() {
    let (n, mut left, mut field, mut given, mut saved, mut after) = (cases(40_000), 0, 0, 0, 0, 0);
    for i in 0..n {
        let mut g = gen(0xb2, i);
        let s = sites(&mut g);
        let v = make::coded(&mut g, &s);
        if !same_sites(&v) || !s.iter().all(|h| same_site(h)) { left += 1; continue }
        let k = g.key();
        let rnd = g.bytes(24 * 220 + 328 * 16);
        // The same store, byte for byte: what one writes the other opens.
        let store = our_rebuild(&k, &v, &rnd);
        assert!(Some(&store) == r269::rebuild(&k, &v, &rnd).as_ref(), "case {i}: another store than 26.9's");
        for h in &s {
            let (b, r) = (ours(GET, &k, &store, h, NONE, NONE, NONE), r269::get(&k, &store, h));
            assert!(b == r, "case {i}: get");
            field += without(r).1;
            assert!(our_find(&k, &store, h) == r269::find(&k, &store, h), "case {i}: find");
        }
        given += codes(&mut g, &k, &store, &s);
        // Logins saved while locked.
        let mut store = store;
        for _ in 0..1 + g.below(2) {
            let mut c = make::credential(&mut g);
            c.passkey = None;
            let host = make::sided(&mut g, &s);
            if !same_site(&host) { continue }
            let c = serde_json::to_vec(&c).unwrap();
            let rnd = g.bytes(48 + 328 * 4);
            let was = g.chance(50).then(|| g.pick(&USERS).to_string());
            let (op, name) = if let Some(w) = &was { (UPSERT_EDIT, w.as_bytes()) } else { (UPSERT, NONE) };
            let (b, r) = (ours(op, &k, &store, &host, &c, name, &rnd), r269::save(&k, &store, &host, &c, was.as_deref(), &rnd));
            assert!(b == r, "case {i}: a save");
            if let Some(x) = b { store = x; saved += 1; }
        }
        after += codes(&mut g, &k, &store, &s);
    }
    println!("26.9: cases={n}, left out {left}; stores the same byte for byte, logins with their whole host {field}; codes {given}, after {saved} saves {after}; differences=0");
    assert!(left < n / 2 && field > 0 && given > 0 && after > 0);
}

#[test]
fn c_26_7_and_ours() {
    let (n, mut left, mut field, mut given, mut after, mut theirs) = (cases(20_000), 0, 0, 0, 0, 0);
    for i in 0..n {
        let mut g = gen(0xc3, i);
        let s = sites(&mut g);
        let v = make::coded(&mut g, &s);
        if !same_sites(&v) || !s.iter().all(|h| same_site(h)) { left += 1; continue }
        let k = g.key();
        let rnd = g.bytes(24 * 220 + 328 * 16);
        // 26.7 in our store: every login and every search as ours.
        let store = our_rebuild(&k, &v, &rnd);
        for h in &s {
            let (b, n) = without(ours(GET, &k, &store, h, NONE, NONE, NONE));
            field += n;
            assert!(without(r267::get(&k, &store, h)) == (b, 0), "case {i}: 26.7 gets other logins");
            assert!(our_find(&k, &store, h) == r267::find(&k, &store, h), "case {i}: 26.7 finds others");
        }
        given += codes(&mut g, &k, &store, &s);
        // One it saves there: ours reads on.
        let rnd2 = g.bytes(48 + 328 * 4);
        let c = br#"{"username":"kim","password":"new"}"#;
        if let Some(x) = r267::save(&k, &store, &s[0], c, None, &rnd2) { after += codes(&mut g, &k, &x, &s); }
        // Ours in 26.7's store, and a save of ours in it.
        let old = r267::rebuild(&k, &v, &rnd).unwrap();
        for h in &s {
            let b = ours(GET, &k, &old, h, NONE, NONE, NONE);
            assert!(b == r267::get(&k, &old, h), "case {i}: ours gets other logins");
            assert!(our_find(&k, &old, h) == r267::find(&k, &old, h), "case {i}: ours finds others");
        }
        theirs += codes(&mut g, &k, &old, &s);
        assert!(ours(UPSERT, &k, &old, &s[0], c, NONE, &rnd2) == r267::save(&k, &old, &s[0], c, None, &rnd2), "case {i}: a save in 26.7's");
    }
    println!("26.7: cases={n}, left out {left}; logins with their whole host in our stores {field}; codes {given}, after it saved there {after}, of its own stores {theirs}; differences=0");
    assert!(field > 0 && given > 0 && after > 0 && theirs > 0);
}

#[test]
fn d_stores_of_an_older_build_of_ours() {
    let Ok(path) = std::env::var("VQ_OLD_STORES") else { return println!("older: no VQ_OLD_STORES") };
    let (mut n, mut logins, mut given) = (0, 0, 0);
    let s = vec!["google.com".to_string()];
    for line in std::fs::read_to_string(path).unwrap().lines() {
        let (k, store) = line.split_once(' ').unwrap();
        let (k, store): ([u8; 32], &[u8]) = (hex::decode(k).unwrap().try_into().unwrap(), store.as_bytes());
        n += 1;
        assert!(&ours(STORE, &k, store, "", NONE, NONE, NONE).unwrap()[8..] == store);
        let got = ours(GET, &k, store, "google.com", NONE, NONE, NONE);
        assert!(got == r269::get(&k, store, "google.com") && our_find(&k, store, "google") == r269::find(&k, store, "google"));
        let (v, with) = without(got);
        assert_eq!(with, 0);
        logins += v.and_then(|v| v.as_array().map(Vec::len)).unwrap_or(0);
        given += codes(&mut Gen(n), &k, store, &s);
    }
    println!("older: {n} stores of an older build, {logins} logins, {given} codes; differences=0");
    assert!(n > 0 && logins > 0 && given > 0);
}

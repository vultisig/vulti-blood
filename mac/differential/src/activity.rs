//! Activity, the decoy vault and backups: `ActivityBox`, `activity_event`, `activity_line`, `decoy_entry`
//! and what an `UnlockedVault` does for them. All vaults and logs are made here, with the case program's random bytes.
//!
//! What two `UnlockedVault`s hold cannot be compared: that a decoy's session is the same shows in its tag
//! and in what it reads and writes. After each call that changes a box or a log its bytes are compared.

use crate::common::*;
use crate::entries::{entry, some_text};
use crate::sessions::{blob, failed, finalize, list, made, other, set, text, with, without};
use crate::slice::{totp, when, DAY, HOSTS, NOW};
use hmac::{Hmac, KeyInit, Mac};
use sha2::Sha256;
use std::sync::Arc;
use vulti_core::seal3::{seal, HybridPublic};
use vulti_ffi::*;

type Got<T> = Result<T, VultiError>;

/// What was drawn since the last case is not the next one's.
fn fresh() { GIVEN.lock().unwrap().1.clear(); }
fn bit(r: &Got<bool>) -> Answer { match r { Ok(b) => Some(vec![0, *b as u8]), Err(e) => failed(e) } }

impl F {
    pub fn event(self, e: &ActivityEvent) -> F { self.s(&e.id).u64(e.at).u8(e.device).s(&e.kind).s(&e.site).s(&e.name).u32(e.count).bit(e.in_decoy) }
    pub fn events(self, all: &[ActivityEvent]) -> F { all.iter().fold(self.u32(all.len() as u32), F::event) }
    fn blobs(self, all: &[BackupBlob]) -> F { all.iter().fold(self.u32(all.len() as u32), |f, b| f.s(&b.id).u64(b.size)) }
}

// ------------------------------------------------------------ what to ask

const KINDS: [&str; 21] = [
    "unlock", "get", "get_none", "get_refused", "fill", "add", "edit", "device_added", "device_refreshed", "shared", "unshared", "saves_taken",
    "decoy", "renamed", "code_given", "passkey", "code_shown", "cvv_shown", "a_new_kind_", "", "tab\tand \u{85}a kind that is longer than it may be é",
];

fn a_site(r: &mut Rng) -> String {
    match r.below(12) {
        0 => some_text(r),
        1 => "\"\\\"\\\"\\".repeat(1 + r.below(24) as usize),
        2 => "é\u{1}密\u{9f}🔑".repeat(1 + r.below(20) as usize),
        3 => " Bank ".into(),
        4 => "a".repeat(94 + r.below(5) as usize),
        _ => r.pick(&HOSTS).into(),
    }
}
fn a_name(r: &mut Rng) -> String { if r.chance(3) { String::new() } else if r.chance(3) { a_site(r) } else { some_text(r) } }

fn event(r: &mut Rng) -> ActivityEvent {
    ActivityEvent {
        id: match r.below(8) { 0 => format!("e{}", r.below(9)), 1 => some_text(r), 2 => "0123456789abcdef".repeat(3), _ => format!("{:016x}", r.next()) },
        at: if r.chance(3) { when(r) } else { NOW - r.below(9) * 100 },
        device: if r.chance(2) { 0 } else { r.below(5) as u8 },
        kind: r.pick(&KINDS).into(), site: a_site(r), name: a_name(r),
        count: [0, 1, 2, 4_294_967_295][r.below(4) as usize], in_decoy: r.chance(6),
    }
}

fn events(r: &mut Rng, most: u64) -> Vec<ActivityEvent> {
    let mut all: Vec<ActivityEvent> = vec![];
    for _ in 0..r.below(most) {
        let mut e = event(r);
        // One id twice, and one event under two ids.
        if r.chance(8) { if let Some(x) = all.last() { let id = std::mem::take(&mut e.id); e = x.clone(); if r.chance(2) { e.id = id; } else { e.count ^= 1; } } }
        all.push(e);
    }
    all
}

fn now(r: &mut Rng) -> u64 { if r.chance(12) { when(r) } else { NOW + r.below(2 * DAY) } }

fn free(r: &mut Rng, n: u64) {
    case("activity_box_size", &[], &[], Some(activity_box_size().to_le_bytes().to_vec()));
    case("activity_max_shown", &[], &[], Some(activity_max_shown().to_le_bytes().to_vec()));
    for _ in 0..n {
        let (kind, site, name, count, at) = (r.pick(&KINDS).to_string(), a_site(r), a_name(r), r.next() as u32, when(r));
        fresh();
        let e = activity_event(kind.clone(), site.clone(), name.clone(), count, at);
        case("activity_event", &[kind.as_bytes(), site.as_bytes(), name.as_bytes()], &[count as u64, at], Some(F::default().event(&e).0));
        let e = event(r);
        case("activity_line", &[&F::default().event(&e).0], &[], Some(F::default().s(&activity_line(e.clone())).0));
        let texts = |r: &mut Rng| -> Vec<String> { (0..r.below(6)).map(|_| if r.chance(2) { format!("e{}", r.below(99)) } else { some_text(r) }).collect() };
        let s = DecoyState { vault: (0..r.below(40)).map(|_| r.next() as u8).collect(), ids: texts(r), created_at: when(r), updated_at: when(r), retired: r.chance(2), shown: texts(r) };
        let f = F::default().b(&s.vault).texts(&s.ids).u64(s.created_at).u64(s.updated_at).bit(s.retired).texts(&s.shown).0;
        case("decoy_entry", &[&f], &[], match decoy_entry(s) { Ok(e) => Some(F::default().u8(0).entry(&e).0), Err(e) => failed(&e) });
    }
    let e = F::default().event(&event(r)).0;
    for bad in [&b""[..], &e[..e.len() - 1], &[&e[..], &[0]].concat()] {
        case("activity_line", &[bad], &[], None);
        case("decoy_entry", &[bad], &[], None);
    }
    for bad in 0..3 { let mut a = [&b"get"[..], b"bank.com", b"x"]; a[bad] = b"\xff"; case("activity_event", &a, &[1, 2], None); }
    case("activity_event", &[b"get", b"", b""], &[1 << 32, 2], None);
}

// --------------------------------------------------------------- a vault

/// Where things are: the vault 30, its session 31, its log 60; the decoy 40, 41, 61; boxes 50, 51.
struct World {
    k: Vec<Arc<KeyShare>>, public: Vec<u8>, parts: Vec<Vec<u8>>, v: Arc<Vault>, decoy: Arc<Vault>,
    /// The vault's secret, for a header sealed by hand.
    m: Vec<u8>,
}

fn unlocked(w: &World) -> Arc<UnlockedVault> { w.v.unlock(w.public.clone(), w.parts.clone()).unwrap() }

/// A session with nothing remembered yet, here and there.
fn session(w: &World) -> Arc<UnlockedVault> {
    let u = unlocked(w);
    fresh();
    case("vault_unlock", &[&w.public, &list(&w.parts)], &[object(30)], makes(31));
    u
}

fn tag(at: u8, u: &UnlockedVault) { case("unlocked_vault_cosign_proof", &[b"ask"], &[object(at)], Some(F::default().b(&u.cosign_proof(b"ask".to_vec())).0)); }

fn open_decoy(at: u8, u: &UnlockedVault, dat: u8, d: &Vault, to: u8) -> Option<Arc<UnlockedVault>> {
    let got = u.open_decoy(d);
    case("unlocked_vault_open_decoy", &[], &[object(at), object(dat)], made(&got, to));
    let got = got.ok()?;
    tag(to, &got);
    Some(got)
}

fn vault_at(at: u8, b: &[u8]) -> Arc<Vault> {
    fresh();
    case("vault_from_bytes", &[b], &[], makes(at));
    Vault::from_bytes(b.to_vec()).unwrap()
}
fn log_at(at: u8, b: &[u8]) -> Arc<VaultLog> {
    fresh();
    case("vault_log_from_bytes", &[b], &[], makes(at));
    VaultLog::from_bytes(b.to_vec()).unwrap()
}
fn log_says(at: u8, l: &VaultLog) { case("vault_log_to_bytes", &[], &[object(at)], blob(&l.to_bytes())); }

fn world(kind: usize) -> World {
    let s = set(kind, b"a vault", 0);
    let k: Vec<_> = (0..3).map(|i| finalize(i as u8, &s.sessions[i], &s.dealings, &s.parts[i], 10 + i as u8).unwrap()).collect();
    for at in 0..3 { ends(at); }
    fresh();
    let v = create_vault_unlocked(&k[0]).unwrap();
    let m = GIVEN.lock().unwrap().1[..32].to_vec();
    case("create_vault_unlocked", &[], &[object(10)], Some(F::default().u8(0).u64(object(30)).u64(object(31)).0));
    fresh();
    let got = v.unlocked.create_decoy(&k[1]);
    case("unlocked_vault_create_decoy", &[], &[object(31), object(11)], made(&got, 40));
    let decoy = got.unwrap();
    case("vault_to_bytes", &[], &[object(40)], blob(&decoy.to_bytes()));
    let (public, ask) = (k[0].public_shares().unwrap(), v.vault.unlock_challenge().unwrap());
    let parts = (0..2).map(|i| k[i].partial_unlock(ask.clone()).unwrap()).collect();
    fresh();
    tag(31, &v.unlocked);
    ends(31);
    World { k, public, parts, v: v.vault, decoy, m }
}

/// A decoy's own decoy, whose session knows the `k` it was given; and one that is another's.
fn decoys(w: &World, last: &Option<World>) {
    let u = session(w);
    let d = open_decoy(31, &u, 40, &w.decoy, 41).unwrap();
    assert!(open_decoy(31, &u, 30, &w.v, 42).is_none() && open_decoy(41, &d, 40, &w.decoy, 42).is_none());
    fresh();
    let got = d.create_decoy(&w.k[0]);
    case("unlocked_vault_create_decoy", &[], &[object(41), object(10)], made(&got, 43));
    let dd = got.unwrap();
    case("vault_to_bytes", &[], &[object(43)], blob(&dd.to_bytes()));
    assert!(open_decoy(41, &d, 43, &dd, 44).is_some() && open_decoy(31, &u, 43, &dd, 45).is_none());
    if let Some(l) = last { let x = vault_at(45, &l.decoy.to_bytes().unwrap()); assert!(open_decoy(31, &u, 45, &x, 46).is_none()); ends(45); }
    // Its public part damaged: what is not looked at, and what is.
    let b = text(&w.decoy.to_bytes().unwrap());
    for (name, to) in [("wrapped_m", "\"zz\""), ("entry3", "\"zz\""), ("entry3", "\"00\""), ("retire_pq", "\"zz\"")] {
        let x = vault_at(45, with(&b, name, 0, to).as_bytes());
        if open_decoy(31, &u, 45, &x, 46).is_some() { ends(46); }
        ends(45);
    }
    for at in [31, 41, 43, 44] { ends(at); }
}

fn pieces(r: &mut Rng, w: &World, n: u64) {
    let u = session(w);
    for i in 0..n {
        let me = if i % 12 == 0 { 0 } else { [1, 2, 3, 4, 5, 6, 255][r.below(7) as usize] };
        let all: Vec<Entry> = (0..r.below(6)).map(|_| {
            let mut e = entry(r);
            if r.chance(2) { e.totp = Some(totp(r)); e.owner_code = false; }
            if r.chance(2) {
                let mut i = crate::entries::item(r);
                if r.chance(2) { i.kind = "card".into(); }
                if r.chance(2) { i.fields.insert("cvv".into(), r.pick(&["123", "1234", "", "12", "12a", " 123 "]).into()); }
                if r.chance(2) { i.fields.insert("pin".into(), "4711".into()); }
                e.item = Some(i);
            }
            e
        }).collect();
        let got = u.code_pieces(all.clone(), me);
        case("unlocked_vault_code_pieces", &[&F::default().entries(&all).0], &[object(31), me as u64], match &got { Ok(all) => Some(F::default().u8(0).entries(all).0), Err(e) => failed(e) });
    }
    ends(31);
}

// ------------------------------------------------------------- the box

const CELLS: usize = 4 + 1233 + 16 + 64 * 32;
const HALF: usize = 1410;
fn un_hex(s: &str) -> Vec<u8> { (0..s.len() / 2).map(|i| u8::from_str_radix(&s[2 * i..2 * i + 2], 16).unwrap()).collect() }
fn key(v: &Vault) -> HybridPublic { HybridPublic::from_bytes(&un_hex(crate::sessions::get(&text(&v.to_bytes().unwrap()), "entry3", 0).trim_matches('"'))).unwrap() }
fn sealed(to: &HybridPublic, plain: &[u8], aad: &[u8]) -> Vec<u8> { seal(to, plain, aad, &mut vulti_core::rng::OsRng).unwrap() }

/// What a locked device could seal that no app does.
fn cell(r: &mut Rng) -> Vec<u8> {
    let texts = |r: &mut Rng| serde_json::to_string(&if r.chance(3) { "ctl \u{1}\u{7f} and long é".repeat(4) } else { some_text(r) }).unwrap();
    let mut row = vec![texts(r), when(r).to_string(), r.below(4).to_string(), texts(r), texts(r), texts(r), r.below(9).to_string(), r.below(3).to_string()];
    match r.below(16) {
        0 => { row.pop(); }
        1 => row.push("1".into()),
        2 => { let i = r.below(8) as usize; row[i] = r.pick(&["256", "4294967296", "-1", "1.0", "null", "\"x\"", "18446744073709551616", "[]"]).into(); }
        3 => row[7] = "255".into(),
        _ => {}
    }
    let mut json = format!("[{}]", row.join(if r.chance(4) { " , " } else { "," })).into_bytes();
    match r.below(16) { 0 => json.push(b' '), 1 => json.push(b'x'), 2 => { json[3] = 0xff; } 3 => json.clear(), _ => {} }
    json.truncate(252);
    let mut n = json.len() as u32;
    match r.below(16) { 0 => n = 253, 1 => n = u32::MAX, 2 => n = 0, 3 => n = 252, _ => {} }
    let mut p = [&n.to_be_bytes()[..], &json].concat();
    p.resize(256, 0);
    p
}

fn box_says(at: u8, b: &ActivityBox) { case("activity_box_to_bytes", &[], &[object(at)], Some(F::default().b(&b.to_bytes()).0)); }
fn box_at(at: u8, b: &[u8]) -> Option<Arc<ActivityBox>> {
    fresh();
    let got = ActivityBox::from_bytes(b.to_vec());
    case("activity_box_from_bytes", &[b], &[], made(&got, at));
    got.ok()
}

fn read(at: u8, u: &UnlockedVault, b: &ActivityBox, device: u8) -> usize {
    let got = u.open_activity_box(b, device);
    case("unlocked_vault_open_activity_box", &[], &[object(at), object(50), device as u64], Some(F::default().events(&got).0));
    got.len()
}

fn mark_decoy(at: u8, u: &UnlockedVault, b: &ActivityBox, dat: u8, d: &Vault, wanted: &[Entry]) -> Option<bool> {
    let got = u.set_activity_decoy(b, d, wanted.to_vec());
    changes("unlocked_vault_set_activity_decoy", &[&F::default().entries(wanted).0], &[object(at), object(50), object(dat)], bit(&got));
    got.ok()
}

fn record(r: &mut Rng, b: &ActivityBox, vat: u8, v: &Vault, known: &[Entry]) {
    let kinds = if r.chance(2) { KINDS } else { ["get"; 21] };
    let (kind, site, name, at) = (r.pick(&kinds).to_string(), a_site(r), a_name(r), when(r));
    // Often a saved login that was found with no site of its own: it is then on the site that was asked for.
    let same = if !known.is_empty() && r.chance(4) { Some(r.pick_of(known).clone()) } else { None };
    let site = same.as_ref().map_or(site, |e| e.host.clone());
    let mut found: Vec<FoundLogin> = (0..r.below(4)).map(|_| {
        let e = if known.is_empty() || r.chance(3) { entry(r) } else { r.pick_of(known).clone() };
        FoundLogin {
            site: if r.chance(4) { String::new() } else { e.host }, username: e.username, password: e.password,
            totp: e.totp, notes: e.notes, ..a_login()
        }
    }).collect();
    if let Some(e) = same { found.push(FoundLogin { username: e.username, password: e.password, ..a_login() }); }
    let f = found.iter().fold(F::default().u32(found.len() as u32), |f, l| f.s(&l.site).s(&l.username).s(&l.password)).0;
    fresh();
    let got = b.record(v, kind.clone(), site.clone(), name.clone(), found, at);
    changes("activity_box_record", &[kind.as_bytes(), site.as_bytes(), name.as_bytes(), &f], &[object(50), object(vat), at], match &got { Ok(()) => Some(vec![0]), Err(e) => failed(e) });
}
fn a_login() -> FoundLogin {
    FoundLogin { site: String::new(), username: String::new(), password: String::new(), totp: None, file: None, notes: String::new(), shared: false, recent: false, owner_code: false, card: None, id: String::new(), file_ref: None, item: None }
}

fn boxes(r: &mut Rng, w: &World, last: &Option<World>, scale: u64) {
    fresh();
    let b = ActivityBox::new();
    case("activity_box_new", &[], &[], makes(50));
    box_says(50, &b);
    let bytes = b.to_bytes();
    for bad in [&bytes[..bytes.len() - 1], &[&bytes[..], &[0]].concat(), b"", &[b"VAB2", &bytes[4..]].concat(), &[b"XAB3", &bytes[4..]].concat()] { assert!(box_at(51, bad).is_none()); }
    let (u, wanted) = (session(w), (0..8).map(|_| entry(r)).collect::<Vec<_>>());
    let d = open_decoy(31, &u, 40, &w.decoy, 41).unwrap();
    assert_eq!(read(31, &u, &b, 1), 0);
    // Before the decoy is known, and after; the same again changes nothing.
    for _ in 0..12 { record(r, &b, 30, &w.v, &wanted); }
    assert_eq!(mark_decoy(31, &u, &b, 40, &w.decoy, &wanted), Some(true));
    assert_eq!(mark_decoy(31, &u, &b, 40, &w.decoy, &wanted), Some(false));
    box_says(50, &b);
    for _ in 0..60 * scale { record(r, &b, 30, &w.v, &wanted); }
    box_says(50, &b);
    assert!(read(31, &u, &b, 2) > 60);
    assert!(read(41, &d, &b, 3) > 3);
    // Other marks: none, more than there is room for, the same twice.
    let mut many: Vec<Entry> = (0..80).map(|_| entry(r)).collect();
    many.push(many[0].clone());
    for all in [&[][..], &many[..], &many[..63], &many[..1]] { mark_decoy(31, &u, &b, 40, &w.decoy, all); box_says(50, &b); }
    // Not this vault's decoy, and by another session.
    assert!(mark_decoy(31, &u, &b, 30, &w.v, &wanted).is_none() && mark_decoy(41, &d, &b, 40, &w.decoy, &wanted).is_none());
    // A vault whose entry key does not read, with and without a key for the decoy in the box.
    let v = text(&w.v.to_bytes().unwrap());
    let odd: Vec<Arc<Vault>> = [("\"zz\"", 45), ("\"00\"", 46)].iter().map(|(to, at)| vault_at(*at, with(&v, "entry3", 0, to).as_bytes())).collect();
    let point = vault_at(47, with(&v, "entry3", 0, &format!("\"05{}", &crate::sessions::get(&v, "entry3", 0)[3..])).as_bytes());
    for _ in 0..3 { record(r, &b, 45, &odd[0], &wanted); record(r, &b, 46, &odd[1], &wanted); record(r, &b, 47, &point, &wanted); }
    box_says(50, &b);
    // A box without a decoy key, with cells of any kind.
    let mut x = b.to_bytes();
    ends(50);
    x[4] = 9;
    let (mine, theirs) = (key(&w.v), key(&w.decoy));
    for i in 0..128 {
        let (to, half) = if r.chance(3) { (&theirs, 1) } else { (&mine, r.below(2) as usize) };
        let mut p = cell(r);
        if r.chance(16) { p.truncate(256); p[..4].fill(0); }
        let s = sealed(to, &p, if r.chance(20) { b"vulti/activity/v2" } else { b"vulti/activity/v1" });
        let at = CELLS + (2 * i + half) * HALF;
        x[at..at + HALF].copy_from_slice(&s);
    }
    let b = box_at(50, &x).unwrap();
    for _ in 0..6 { record(r, &b, 30, &w.v, &wanted); record(r, &b, 45, &odd[0], &wanted); }
    box_says(50, &b);
    assert!(read(31, &u, &b, 255) > 30);
    assert!(read(41, &d, &b, 0) > 10);
    if let Some(l) = last {
        let other = l.v.unlock(l.public.clone(), l.parts.clone()).unwrap();
        vault_at(48, &l.v.to_bytes().unwrap());
        case("vault_unlock", &[&l.public, &list(&l.parts)], &[object(48)], makes(49));
        assert_eq!(read(49, &other, &b, 1), 0);
        for at in [48, 49] { ends(at); }
    }
    for at in [31, 41, 45, 46, 47, 50] { ends(at); }
    // A call with a damaged argument: boxes of their own, whatever becomes of them.
    let small = box_at(50, &x).unwrap();
    for _ in 0..20 {
        let f = F::default().u32(1).s("bank.com").s("me").s("pw").0;
        fresh();
        let found = FoundLogin { site: "bank.com".into(), username: "me".into(), password: "pw".into(), ..a_login() };
        small.record(&w.v, "get".into(), "bank.com".into(), "".into(), vec![found], NOW).unwrap();
        case("activity_box_record", &[b"get", b"bank.com", b"", &f], &[object(50), object(30), NOW], Some(vec![0]));
        ends(50); case("activity_box_from_bytes", &[&small.to_bytes()], &[], makes(50));
    }
    for (i, bad) in [&b"\xff"[..], b"\xff", b"\xff", b"\x01\0\0\0", b"\0\0\0\0\0", b"\xff\xff\xff\xff"].iter().enumerate() {
        let mut a = [&b"get"[..], b"", b"", &[0; 4]];
        a[i.min(3)] = bad;
        case("activity_box_record", &a, &[object(50), object(30), 1], None);
    }
    ends(50);
}

// --------------------------------------------------- the records in the log

/// An activity record as another version, or nobody, writes it.
fn odd_record(r: &mut Rng) -> Entry {
    let rows: Vec<String> = events(r, 9).iter().map(|e| format!("[{},{},{},{},{},{},{},{}]", serde_json::to_string(&e.id).unwrap(), e.at, e.device,
        serde_json::to_string(&e.kind).unwrap(), serde_json::to_string(&e.site).unwrap(), serde_json::to_string(&e.name).unwrap(), e.count, e.in_decoy as u8)).collect();
    let mut notes = format!("[{}]{}", rows.join(","), r.pick(&["", "   ", "\u{3000}\n", "x"]));
    if r.chance(6) { notes = r.pick(&["", "{}", "null", "[1]", "[]"]).into(); }
    Entry { id: format!("vulti-activity-{}", r.pick(&["1", "2", "3", "+2", "03", "255", "256", "", "x", "0"])), notes, updated_at: when(r), created_at: NOW, ..an_entry() }
}
fn an_entry() -> Entry { Entry::default() }

/// A log of `v` as other devices left it, and what is in it.
fn a_log(r: &mut Rng, u: &UnlockedVault, v: &Vault, most: u64) -> (Vec<u8>, Vec<Entry>) {
    let l = VaultLog::new();
    let mut all = vec![];
    for _ in 0..r.below(most) {
        let mut e = entry(r);
        if r.chance(2) { e.totp = None; e.owner_code = false; }
        // Dates apart: of two versions with one date the Rust takes any.
        e.updated_at = NOW - r.below(900 * DAY);
        if let Ok(s) = if r.chance(4) { v.seal_entry(e.clone()) } else { u.seal_entry(v, e.clone()) } { l.add(s); all.push(e); }
    }
    if r.chance(2) { for _ in 0..r.below(4) { l.add(u.seal_entry(v, odd_record(r)).unwrap()); } }
    for d in 1..1 + r.below(4) as u8 { let n = [4, 12, 160][r.below(3) as usize]; u.add_activity(v, &l, d, events(r, n), NOW - r.below(9 * DAY)).unwrap(); }
    if r.chance(3) { l.add(vec![3; 1300]); }
    if r.chance(3) { u.reconcile(v, &l, NOW - 5).unwrap(); }
    (l.to_bytes().unwrap(), all)
}

/// `add_activity`; what it left of the log.
fn add(r: &mut Rng, at: u8, u: &UnlockedVault, vat: u8, v: &Vault, lat: u8, l: &VaultLog, all: Vec<ActivityEvent>) -> Option<bool> {
    let (device, now) = (if r.chance(8) { r.next() as u8 } else { 1 + r.below(3) as u8 }, now(r));
    fresh();
    let got = u.add_activity(v, l, device, all.clone(), now);
    changes("unlocked_vault_add_activity", &[&F::default().events(&all).0], &[object(at), object(vat), object(lat), device as u64, now], bit(&got));
    log_says(lat, l);
    got.ok()
}

struct Two<'a> { log: &'a VaultLog, d: &'a Vault, dat: u8, dl: &'a VaultLog }
fn keep(r: &mut Rng, at: u8, u: &UnlockedVault, vat: u8, v: &Vault, t: &Two, wanted: &[Entry]) -> Option<(bool, bool)> {
    let (device, now) = (1 + r.below(3) as u8, now(r));
    fresh();
    let got = u.keep_decoy_activity(v, t.log, t.d, t.dl, device, wanted.to_vec(), now);
    changes("unlocked_vault_keep_decoy_activity", &[&F::default().entries(wanted).0], &[object(at), object(vat), object(60), object(t.dat), object(61), device as u64, now],
        match &got { Ok(g) => Some(vec![0, g.decoy_changed as u8, g.real_changed as u8]), Err(e) => failed(e) });
    log_says(60, t.log);
    log_says(61, t.dl);
    got.ok().map(|g| (g.decoy_changed, g.real_changed))
}

fn records(r: &mut Rng, w: &World, n: u64) {
    let mut seen = [0u32; 8];
    for _ in 0..n {
        // Made by sessions that are not in the cases: the one here has read nothing yet.
        let (bu, bd) = { let u = unlocked(w); let d = u.open_decoy(&w.decoy).unwrap(); (u, d) };
        let (b, entries) = a_log(r, &bu, &w.v, 12);
        let (db, _) = a_log(r, &bd, &w.decoy, 5);
        let (u, l, dl) = (session(w), log_at(60, &b), log_at(61, &db));
        let d = open_decoy(31, &u, 40, &w.decoy, 41).unwrap();
        let mut known: Vec<ActivityEvent> = vec![];
        for _ in 0..6 {
            let mut some = events(r, 6);
            if r.chance(3) && !known.is_empty() { some = vec![r.pick_of(&known).clone()]; }
            known.extend(some.clone());
            match r.below(4) {
                // In the decoy, while it is open.
                0 => { add(r, 41, &d, 40, &w.decoy, 61, &dl, some); }
                1 | 2 => { if let Some(x) = add(r, 31, &u, 30, &w.v, 60, &l, some) { seen[x as usize] += 1; } }
                _ => {
                    let wanted: Vec<Entry> = entries.iter().filter(|_| r.chance(2)).cloned().collect();
                    let t = Two { log: &l, d: &w.decoy, dat: 40, dl: &dl };
                    if let Some((a, b)) = keep(r, 31, &u, 30, &w.v, &t, &wanted) { seen[2 + a as usize] += 1; seen[4 + b as usize] += 1; }
                    if r.chance(2) { if let Some((a, b)) = keep(r, 31, &u, 30, &w.v, &t, &wanted) { seen[2 + a as usize] += 1; seen[4 + b as usize] += 1; } }
                }
            }
        }
        // Another vault's log and key, and this log with a vault that reads as another: remembered apart.
        if r.chance(2) { add(r, 31, &u, 40, &w.decoy, 61, &dl, known.clone()); }
        if r.chance(2) { let some = events(r, 5); add(r, 31, &u, 30, &w.v, 61, &dl, some); }
        // A vault nothing can be sealed to: a session that remembers it not, with a log to tidy or an empty one.
        let to = r.pick(&["\"zz\"", "\"00\"", "\"\""]).to_string();
        let (v2, d2) = (text(&w.v.to_bytes().unwrap()), text(&w.decoy.to_bytes().unwrap()));
        let (v2, d2) = (vault_at(45, with(&v2, "entry3", 0, &to).as_bytes()), vault_at(46, with(&d2, "entry3", 0, &to).as_bytes()));
        let some = vec![event(r)];
        if add(r, 31, &u, 45, &v2, 60, &l, some).is_none() { seen[6] += 1; }
        let own = vec![ActivityEvent { kind: "unlock".into(), ..event(r) }];
        add(r, 41, &d, 40, &w.decoy, 61, &dl, own);
        let t = Two { log: &l, d: &w.decoy, dat: 40, dl: &dl };
        if keep(r, 31, &u, 45, &v2, &t, &entries).is_none() { seen[7] += 1; }
        assert!(keep(r, 31, &u, 30, &w.v, &Two { d: &d2, dat: 46, ..t }, &entries).is_none());
        for at in [31, 41, 60, 61, 45, 46] { ends(at); }
    }
    // Not all in so few: said, not required of one round.
    if std::env::var("VB_SEEN").is_ok() { eprintln!("add false/true {:?}, decoy changed no/yes {:?}, real {:?}, a vault without a key refused {:?}", &seen[..2], &seen[2..4], &seen[4..6], &seen[6..]); }
}

// -------------------------------------------------------------- backups

fn a_blob(r: &mut Rng) -> BackupBlob {
    let id: String = (0..64).map(|_| b"0123456789abcdef"[r.below(16) as usize] as char).collect();
    BackupBlob { id, size: [1, 16_777_256, 1 + r.below(1 << 24)][r.below(3) as usize] }
}

/// Some lists of blobs a header may not have.
fn spoiled(r: &mut Rng, all: &mut Vec<BackupBlob>) {
    if all.is_empty() { all.push(a_blob(r)); }
    let i = r.below(all.len() as u64) as usize;
    match r.below(7) {
        0 => all[i].size = 0,
        1 => all[i].size = 16_777_257,
        2 => all.push(all[i].clone()),
        3 => { all[i].id.pop(); }
        4 => all[i].id = all[i].id.replacen(|c: char| c.is_ascii_hexdigit(), "A", 1),
        5 => all[i].id = "é".repeat(32),
        _ => all[i].size = u64::MAX,
    }
}

struct Ask<'a> { at: u8, u: &'a UnlockedVault, vat: u8, v: &'a Vault }

fn header(r: &mut Rng, a: &Ask, share: (u8, &KeyShare), l: &VaultLog, blobs: Vec<BackupBlob>) -> Got<Vec<u8>> {
    let (files, now) = (r.chance(2), when(r));
    fresh();
    let got = a.u.backup_header(a.v, share.1, l, blobs.clone(), files, now);
    case("unlocked_vault_backup_header", &[&F::default().blobs(&blobs).0], &[object(a.at), object(a.vat), object(share.0), object(60), files as u64, now], blob(&got));
    got
}

fn open_backup(a: &Ask, head: &[u8]) -> bool {
    fresh();
    let got = a.u.open_backup(a.v, head.to_vec());
    case("unlocked_vault_open_backup", &[head], &[object(a.at), object(a.vat)],
        match &got { Ok(b) => Some(F::default().u8(0).u64(b.created_at).bit(b.with_files).blobs(&b.blobs).u64(object(62)).0), Err(e) => failed(e) });
    let Ok(b) = got else { return false };
    log_says(62, &b.log);
    ends(62);
    true
}

fn mac(key: &[u8], parts: &[&[u8]]) -> Vec<u8> {
    let mut m = <Hmac<Sha256> as KeyInit>::new_from_slice(key).unwrap();
    for p in parts { m.update(p); }
    m.finalize().into_bytes().to_vec()
}
fn hexed(b: &[u8]) -> String { b.iter().map(|b| format!("{b:02x}")).collect() }

/// A head whose sealed header is `body`, tagged as `author` does.
fn forged(w: &World, head: &[u8], body: &str, tag: Option<String>) -> Vec<u8> {
    let n = u32::from_be_bytes(head[16..20].try_into().unwrap()) as usize;
    let public = &head[20..20 + n];
    let json = serde_json::to_vec(&serde_json::json!({ "body": body, "auth": tag })).unwrap();
    let s = sealed(&key(&w.v), &json, &[b"vulti/backup/v1", b"VULTIBAK".as_slice(), &2u32.to_be_bytes(), public].concat());
    [b"VULTIBAK".as_slice(), &2u32.to_be_bytes(), &((4 + n + s.len()) as u32).to_be_bytes(), &(n as u32).to_be_bytes(), public, &s].concat()
}

fn backups(r: &mut Rng, w: &World, last: &Option<World>, n: u64) {
    let u = session(w);
    let d = open_decoy(31, &u, 40, &w.decoy, 41).unwrap();
    let bu = unlocked(w);
    let (mine, theirs) = (Ask { at: 31, u: &u, vat: 30, v: &w.v }, Ask { at: 41, u: &d, vat: 40, v: &w.decoy });
    let author = mac(&mac(&[0; 32], &[&w.m]), &[b"vulti/author-key/v3", &[1]]);
    for i in 0..n {
        let b = if i == 0 { VaultLog::new().to_bytes().unwrap() } else { a_log(r, &bu, &w.v, 14).0 };
        let l = log_at(60, &b);
        let mut blobs: Vec<BackupBlob> = (0..r.below(5)).map(|_| a_blob(r)).collect();
        let by = r.below(3) as usize;
        let head = header(r, &mine, (10 + by as u8, &w.k[by]), &l, blobs.clone()).unwrap();
        assert!(open_backup(&mine, &head));
        assert!(open_backup(&theirs, &header(r, &theirs, (10, &w.k[0]), &l, vec![]).unwrap()));
        // Another's: the vault, the session, both.
        assert!(!open_backup(&theirs, &head) && !open_backup(&Ask { vat: 40, v: &w.decoy, ..mine }, &head) && !open_backup(&Ask { vat: 30, v: &w.v, ..theirs }, &head));
        assert!(header(r, &Ask { vat: 40, v: &w.decoy, ..mine }, (10, &w.k[0]), &l, vec![]).is_err());
        for _ in 0..4 { let mut x = blobs.clone(); spoiled(r, &mut x); assert!(header(r, &mine, (10, &w.k[0]), &l, x).is_err()); }
        spoiled(r, &mut blobs);
        assert!(header(r, &Ask { vat: 40, v: &w.decoy, ..mine }, (10, &w.k[0]), &l, blobs).is_err());
        // The rest of the vault's public part is not looked at, till it does not read or is too long for a head.
        let v = text(&w.v.to_bytes().unwrap());
        for (name, to) in [("wrapped_m", "\"zz\"".to_string()), ("wrapped_m", "\"\"".into()), ("wrapped_m", format!("\"{}\"", "00".repeat(2100))), ("wrapped_m", "\"0\"".into()), ("retire_pq", "\"q\\\"\\\\é\"".into())] {
            let x = vault_at(45, with(&v, name, 0, &to).as_bytes());
            let a = Ask { vat: 45, v: &x, ..mine };
            if let Ok(h) = header(r, &a, (10, &w.k[0]), &l, vec![]) { open_backup(&a, &h); open_backup(&mine, &h); }
            ends(45);
        }
        // Damaged.
        for _ in 0..30 {
            let mut x = head.clone();
            match r.below(6) {
                0 => x.truncate(r.below(x.len() as u64 + 1) as usize),
                1 => { let at = r.below(24) as usize; x[at] ^= 1 << r.below(8); }
                2 => x.extend([0; 3]),
                3 => { let at = 20 + r.below(400) as usize; x[at] = b"0123456789ABCDEF\"{}:,"[r.below(21) as usize]; }
                4 => { x[11] = r.below(4) as u8; }
                _ => { let at = r.below(x.len() as u64) as usize; x[at] ^= 1 << r.below(8); }
            }
            open_backup(&mine, &x);
        }
        // What is in it: by the vault's own hand, and yet not a header.
        let body = |v: &str, log: &str, blobs: &str| format!("{{\"created_at\":7,\"vault\":{v},\"log\":{log},\"with_files\":true,\"blobs\":{blobs}}}");
        let (log, x) = (text(&b), a_blob(r));
        let good = body(&v, &log, &format!("[{{\"id\":\"{}\",\"size\":{}}}]", x.id, x.size));
        let tagged = |b: &str| Some(hexed(&mac(&author, &[b.as_bytes()])));
        assert!(open_backup(&mine, &forged(w, &head, &good, tagged(&good))));
        assert!(!open_backup(&mine, &forged(w, &head, &good, None)) && !open_backup(&mine, &forged(w, &head, &good, tagged("x"))) && !open_backup(&mine, &forged(w, &head, &good, Some("zz".into()))));
        // A vault whose entry key does not read is no session's, whatever the header says of it.
        let odd = with(&v, "entry3", 0, "\"zz\"");
        let (unread, t) = (vault_at(45, odd.as_bytes()), body(&odd, &log, "[]"));
        assert!(!open_backup(&Ask { vat: 45, v: &unread, ..mine }, &forged(w, &head, &t, tagged(&t))));
        ends(45);
        let theirs_v = text(&w.decoy.to_bytes().unwrap());
        for j in 0..40 {
            let mut t = match j {
                0 => body(&theirs_v, &log, "[]"),
                1 => body(&with(&v, "wrapped_m", 0, "\"zz\""), &log, "[]"),
                2 => body(&with(&v, "retire_pq", 0, "\"zz\""), &log, "[]"),
                3 => body(&with(&v, "retire_ec", 0, crate::sessions::get(&theirs_v, "retire_ec", 0)), &log, "[]"),
                4 => body(&v, &log, &format!("[{{\"id\":\"{0}\",\"size\":1}},{{\"id\":\"{0}\",\"size\":1}}]", x.id)),
                5 => body(&v, &log, "[{\"id\":\"00\",\"size\":1}]"),
                6 => body(&theirs_v, &log, "[{\"id\":\"00\",\"size\":1}]"),
                7 => body(&v, "{\"records\":{\"a\":\"b\",\"a\":\"c\"},\"retired\":{\"x\":\"y\"},\"batches\":{\"n\":{\"ids\":[\"b\",\"a\",\"a\"],\"ec\":\"\",\"pq\":\"q\"}},\"mended\":true}", "[]"),
                8 => body(&v, "{\"records\":{}}", "[]"),
                9 => body(&v, "{\"records\":{},\"retired\":{},\"batches\":null}", "[]"),
                10 => without(&good, "with_files"),
                11 => with(&good, "created_at", 0, "-1"),
                12 => with(&good, "created_at", 0, "7.0"),
                13 => with(&good, "with_files", 0, "1"),
                14 => format!("{good} "),
                15 => format!("{good}x"),
                16 => with(&good, "vault", 0, "{\"more\":1}"),
                _ => text(&other(r, good.as_bytes(), &["created_at", "vault", "log", "with_files", "blobs", "records", "retired", "size"])),
            };
            if j > 30 { t = with(&t, "created_at", 0, r.pick(&["0", "18446744073709551615", "18446744073709551616"])); }
            open_backup(&mine, &forged(w, &head, &t, tagged(&t)));
        }
        ends(60);
    }
    if let Some(l) = last { let x = vault_at(45, &l.v.to_bytes().unwrap()); assert!(!open_backup(&Ask { vat: 45, v: &x, ..mine }, b"VULTIBAK")); ends(45); }
    for at in [31, 41] { ends(at); }
}

// ------------------------------------------------------- not there at all

fn not_there(r: &mut Rng, w: &World) {
    let _u = session(w);
    fresh();
    let small = ActivityBox::new().to_bytes();
    fresh();
    box_at(50, &small).unwrap();
    let none = F::default().u32(0).0;
    let (l, dl) = (log_at(60, &VaultLog::new().to_bytes().unwrap()), log_at(61, &VaultLog::new().to_bytes().unwrap()));
    let e = F::default().events(&[event(r)]).0;
    // Each number in turn: no object, a made-up one, one of another kind.
    let mut each = |name: &str, bytes: &[&[u8]], good: &[u64], objects: usize| for i in 0..objects {
        for bad in [0, object(200), r.next(), if good[i] == object(10) { object(30) } else { object(10) }] { let mut x = good.to_vec(); x[i] = bad; closed(name, bytes, &x); }
    };
    each("activity_box_to_bytes", &[], &[object(50)], 1);
    each("activity_box_record", &[b"get", b"", b"", &none], &[object(50), object(30), 1], 2);
    each("unlocked_vault_open_activity_box", &[], &[object(31), object(50), 1], 2);
    each("unlocked_vault_set_activity_decoy", &[&none], &[object(31), object(50), object(40)], 3);
    each("unlocked_vault_create_decoy", &[], &[object(31), object(10)], 2);
    each("unlocked_vault_open_decoy", &[], &[object(31), object(40)], 2);
    each("unlocked_vault_code_pieces", &[&none], &[object(31), 1], 1);
    each("unlocked_vault_add_activity", &[&e], &[object(31), object(30), object(60), 1, 1], 3);
    each("unlocked_vault_keep_decoy_activity", &[&none], &[object(31), object(30), object(60), object(40), object(61), 1, 1], 5);
    each("unlocked_vault_backup_header", &[&none], &[object(31), object(30), object(10), object(60), 1, 1], 4);
    each("unlocked_vault_open_backup", &[b"VULTIBAK"], &[object(31), object(30)], 2);
    // One log twice: the Rust would wait for itself for ever.
    closed("unlocked_vault_keep_decoy_activity", &[&none], &[object(31), object(30), object(60), object(40), object(60), 1, 1]);
    // Numbers too large, and frames that do not read.
    case("unlocked_vault_open_activity_box", &[], &[object(31), object(50), 256], None);
    case("unlocked_vault_code_pieces", &[&none], &[object(31), 256], None);
    case("unlocked_vault_add_activity", &[&e], &[object(31), object(30), object(60), 256, 1], None);
    case("unlocked_vault_keep_decoy_activity", &[&none], &[object(31), object(30), object(60), object(40), object(61), 256, 1], None);
    case("unlocked_vault_backup_header", &[&none], &[object(31), object(30), object(10), object(60), 2, 1], None);
    for bad in [&b""[..], &[1, 0, 0, 0], &[255; 9], &[0; 5]] {
        case("unlocked_vault_set_activity_decoy", &[bad], &[object(31), object(50), object(40)], None);
        case("unlocked_vault_code_pieces", &[bad], &[object(31), 1], None);
        case("unlocked_vault_add_activity", &[bad], &[object(31), object(30), object(60), 1, 1], None);
        case("unlocked_vault_keep_decoy_activity", &[bad], &[object(31), object(30), object(60), object(40), object(61), 1, 1], None);
        case("unlocked_vault_backup_header", &[bad], &[object(31), object(30), object(10), object(60), 0, 1], None);
    }
    log_says(60, &l);
    log_says(61, &dl);
    for at in [31, 50, 60, 61] { ends(at); }
}

pub fn cases(r: &mut Rng, scale: u64) {
    free(r, 3000 * scale);
    let mut last: Option<World> = None;
    for n in 0..3 * scale {
        let w = world(n as usize % 3);
        if n == 0 { not_there(r, &w); }
        decoys(&w, &last);
        pieces(r, &w, 150);
        boxes(r, &w, &last, 1);
        backups(r, &w, &last, 4);
        records(r, &w, 30);
        for at in [10, 11, 12, 30, 40] { ends(at); }
        last = Some(w);
    }
}

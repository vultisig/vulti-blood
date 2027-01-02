//! The quick store and the memo of the device key's answers.
//!
//! Where Blood asks in two halves: the points of `_begin` are those vulti-ffi asks a key that
//! answers all (of an empty store: a damaged slot stops the Rust before it asks again); `_finish`
//! is what vulti-ffi gives with a key that answers by the script. Stores are compared by their
//! bytes, as both take the same nonces; a memo by its count, by what a rebuild with it still asks,
//! and sealed.

use crate::common::*;
use crate::entries::{entry, some_text};
use crate::passkeys::passkey;
use crate::sessions::{finalize, set};
use crate::slice::{when, HOSTS};
use crate::slots::{bad_answers, device, fresh, hkdf, points, script, Act, Dev};
use chacha20poly1305::{aead::{Aead, KeyInit}, XChaCha20Poly1305, XNonce};
use std::sync::Arc;
use vulti_ffi::*;

type Got<T> = Result<T, VultiError>;

const SITES: [&str; 16] = ["google.com", "google.de", "Google.co.uk", "www.google.com", "github.com", "github.io", "example.com", "a.okta.com", "b.okta.com", "okta.com",
    "10.0.0.1", "::1", "localhost", "paypal", "bank.com.", "accounts.google.com"];
const TITLES: [&str; 10] = ["Tax return", " tax  RETURN ", "google", "Harbour Farm", "Farm (old) gate", "passport", "wifi", "note", "a.b c", ""];
const USERS: [&str; 5] = ["ann@bank.com", "bob", "", "Ann@bank.com", "\"é\u{1}"];

/// The random bytes of the next case.
fn random(b: Vec<u8>) { GIVEN.lock().unwrap().1 = b; }
fn drawn() -> Vec<u8> { std::mem::take(&mut GIVEN.lock().unwrap().1) }

fn site(r: &mut Rng) -> String { if r.chance(8) { r.pick(&HOSTS).into() } else { r.pick(&SITES).into() } }
fn code(r: &mut Rng) -> Totp {
    let mut t = crate::slice::totp(r);
    (t.piece, t.alone) = *r.pick_of(&[(0, false), (0, true), (6, false), (7, true)]);
    t.fixed = r.chance(3);
    t
}

/// An entry a quick store has a use for, mostly.
fn login(r: &mut Rng, id: usize) -> Entry {
    let mut e = entry(r);
    e.id = format!("e{}", if r.chance(20) { 1 } else { id });
    if r.chance(12) { return e }
    (e.quick, e.deleted, e.retired_at) = (!r.chance(8), r.chance(20), if r.chance(20) { 9 } else { 0 });
    e.host = site(r);
    e.username = r.pick(&USERS).into();
    e.password_history.clear();
    e.owner_code = r.chance(12);
    e.totp = r.chance(3).then(|| code(r));
    (e.file, e.item, e.passkey) = (None, None, None);
    e.alt_hosts = if r.chance(3) { (0..1 + r.below(3)).map(|_| site(r)).collect() } else { vec![] };
    match r.below(10) {
        0 => { e.passkey = Some(passkey(r)); if r.chance(2) { e.password.clear(); e.totp = None } }
        1 => {
            (e.host, e.username, e.password) = Default::default();
            e.file = Some(FileRef { label: r.pick(&TITLES).into(), name: some_text(r), mime: "a/b".into(), size: r.next(), blob: "ab".into(), key: if r.chance(4) { "" } else { "0123" }.into(), folder: r.pick(&["", "x/y"]).into() });
        }
        2..=4 => {
            (e.host, e.username, e.password) = Default::default();
            let kind = r.pick(&["card", "card", "identity", "wifi", "note", "ssh", "new"]);
            let of: &[&str] = match kind {
                "card" => &["cardholder", "number", "expiry", "pin", "bank", "network", "cvv"], "identity" => &["document", "name", "number", "issuer", "issued", "expires", "photos"],
                "wifi" => &["ssid", "password", "security"], "ssh" => &["public_key", "key_id", "signer", "private_key", "passphrase"], _ => &["text"],
            };
            let fields = of.iter().filter_map(|k| (!r.chance(4)).then(|| (k.to_string(), match *k { "number" => r.pick(&["4111 1111 1111 1111", " 5500000000000004 ", "", "12"]).into(), "document" => r.pick(&["Passport", "passport", "Driver's licence", " "]).into(), _ => some_text(r) }))).collect();
            e.item = Some(Item { kind: kind.into(), title: if r.chance(3) { String::new() } else { r.pick(&TITLES).into() }, fields, folder: "a/b".into() });
        }
        _ => {}
    }
    e
}

fn query(r: &mut Rng) -> String {
    match r.below(6) {
        0 => r.pick(&["google", "GitHub", "okta", " google. ", "example", "bank", "localhost", "id", "card", "wifi", "note", "ssh", "passport", "harbour", "farm", "OLD", "visa", "4242"]).into(),
        1 => r.pick(&TITLES).into(),
        2 => r.pick(&["", " ", ".", " .. ", "a b", "é", "İ", "x.", "bank..com", "[::1]", "a:b", "example.com..", " Google.. ", "10.0.0.1.."]).into(),
        _ => site(r),
    }
}

fn found(f: F, l: &FoundLogin) -> F {
    f.s(&l.site).s(&l.username).s(&l.password).some(&l.totp, F::totp).some(&l.file, |f, s| f.s(s)).s(&l.notes).bit(l.shared).bit(l.recent).bit(l.owner_code)
        .some(&l.card, |f, c| f.s(&c.holder).s(&c.number).s(&c.expiry))
        .some(&l.item, |f, i| { let mut all: Vec<_> = i.fields.iter().collect(); all.sort(); all.iter().fold(f.s(&i.kind).u32(all.len() as u32), |f, (k, v)| f.s(k).s(v)) })
        .s(&l.id).some(&l.file_ref, F::file)
}
fn credential(f: F, c: &Credential) -> F { f.s(&c.username).s(&c.password).some(&c.totp, F::totp).s(&c.notes).some(&c.passkey, F::passkey).bit(c.recent).s(&c.home) }
fn many<T>(got: Got<Vec<T>>, one: impl Fn(F, &T) -> F) -> Answer { or_error(got, |f, all: &Vec<T>| all.iter().fold(f.u32(all.len() as u32), &one)) }
fn number<T>(got: &Got<Arc<T>>, at: u8) -> Answer { match got { Ok(_) => makes(at), Err(e) => or_error(Err::<(), _>(again(e)), |f, _| f) } }
fn again(e: &VultiError) -> VultiError {
    match e {
        VultiError::Malformed { reason } => VultiError::Malformed { reason: reason.clone() },
        VultiError::DeviceKey { reason } => VultiError::DeviceKey { reason: reason.clone() },
        VultiError::Other { reason } => VultiError::Other { reason: reason.clone() },
        _ => panic!("an error no quick store gives"),
    }
}

const WORK: u8 = 100;

struct Of { key: [u8; 32], at: u8, store: Arc<QuickStore> }

impl Of {
    fn says(&self) { case("quick_store_to_bytes", &[], &[object(self.at)], or_error(self.store.to_bytes(), |f, b| f.b(b))); }

    /// One of the four calls that read.
    fn look(&self, which: usize, q: &str, allow: &[Vec<u8>], script: &[Act]) {
        let ask = |s: &QuickStore, d: Arc<Dev>| match which {
            0 => many(s.get(d, q.into()), credential),
            1 => many(s.find(d, q.into()), found),
            2 => many(s.find_with_files(d, q.into()), found),
            _ => many(s.passkeys(d, q.into(), allow.to_vec()), |f, p| f.passkey(p)),
        };
        let (begin, finish) = [("quick_store_get_begin", "quick_store_get_finish"), ("quick_store_find_begin", "quick_store_find_finish"),
            ("quick_store_find_with_files_begin", "quick_store_find_with_files_finish"), ("quick_store_passkeys_begin", "quick_store_passkeys_finish")][which];
        let all = Dev::new(self.key, &[]);
        let empty = ask(&QuickStore::new(), all.clone());
        case(begin, &[q.as_bytes()], &[], if empty.as_ref().unwrap()[0] == 0 { points(&all.asked()) } else { empty });
        let d = Dev::new(self.key, script);
        let answer = ask(&self.store, d.clone());
        let said = d.answers(&all.asked());
        let list = F::default().bytes(allow).0;
        if which < 3 { case(finish, &[q.as_bytes(), &said], &[object(self.at)], answer) } else { case(finish, &[q.as_bytes(), &list, &said], &[object(self.at)], answer) }
    }

    /// `upsert`, or `upsert_edit` of `was`; and the store after it.
    fn save(&self, host: &str, was: Option<&str>, c: &Credential, script: &[Act]) {
        let put = |s: &QuickStore, d: Arc<Dev>| match was { Some(w) => s.upsert_edit(d, host.into(), w.into(), c.clone()), None => s.upsert(d, host.into(), c.clone()) };
        let all = Dev::new(self.key, &[]);
        let begun = put(&QuickStore::new(), all.clone());
        fresh();
        let frame = credential(F::default(), c).0;
        let answer = match &begun { Ok(()) => makes(WORK), Err(e) => or_error(Err::<(), _>(again(e)), |f, _| f) };
        match was { Some(w) => case("quick_store_upsert_edit_begin", &[host.as_bytes(), w.as_bytes(), &frame], &[object(self.at)], answer), None => case("quick_store_upsert_begin", &[host.as_bytes(), &frame], &[object(self.at)], answer) }
        if begun.is_err() { return }
        case("quick_save_points", &[], &[object(WORK)], points(&all.asked()));
        let d = Dev::new(self.key, script);
        let got = put(&self.store, d.clone());
        let mut bytes = drawn();
        // Blood takes a nonce for each answer, also where a damaged slot stops it before it is used.
        let good = script.iter().take_while(|a| matches!(a, Act::Yes)).count();
        let good = if good == script.len() { all.asked().len() } else { good.min(all.asked().len()) };
        assert!(bytes.len() <= 24 * good);
        bytes.resize(24 * good, 0x77);
        random(bytes);
        let said = d.answers(&all.asked());
        case("quick_save_finish", &[&said], &[object(WORK)], or_error(got, |f, _| f.u8(1)));
        case("quick_save_finish", &[&said], &[object(WORK)], None);
        ends(WORK);
        self.says();
    }
}

struct Memo { at: u8, memo: Arc<QuickKeyMemo> }
impl Memo { fn says(&self) { case("quick_key_memo_count", &[], &[object(self.at)], Some(F::default().u64(self.memo.count()).0)); } }

/// A rebuild into place `to`. `which` 0: without a memo; 1: with; 2: ranked.
#[allow(clippy::too_many_arguments)]
fn rebuild(r: &mut Rng, key: [u8; 32], which: usize, m: &Memo, entries: &[Entry], recent: &[String], decoys: u32, script: &[Act], to: u8) -> Option<Of> {
    // No code that a store may hold: of a login with one the released stores say the whole host (26.9's `code_host`), which this
    // pin of the core does not know. Nor `owner_code`, which becomes such a one (`Totp::owner_marker`). Those stores: harness-quick/tests/released.rs.
    let entries = &entries.iter().cloned().map(|mut e| { if let Some(t) = &mut e.totp { (t.piece, t.alone) = (0, false); } e.owner_code = false; e }).collect::<Vec<_>>()[..];
    let run = |d: Arc<Dev>, memo: Arc<QuickKeyMemo>| match which {
        0 => QuickStore::rebuild(d, entries.to_vec(), decoys),
        1 => QuickStore::rebuild_with(d, memo, entries.to_vec(), decoys),
        _ => QuickStore::rebuild_ranked(d, memo, entries.to_vec(), recent.to_vec(), decoys),
    };
    fresh();
    let all = Dev::new(key, &[]);
    run(all.clone(), m.memo.copy()).ok().unwrap();
    let whole = drawn();
    let asked = all.asked();
    let d = Dev::new(key, script);
    let got = run(d.clone(), m.memo.clone());
    let took = drawn();
    // The first half draws what it may need and 32 bytes more; the second again, if it has to make the store.
    let of = if asked.is_empty() { took.clone() } else { whole };
    random((0..32).map(|_| r.next() as u8).chain(of).collect());
    let (frame, marked) = (F::default().entries(entries).0, F::default().texts(recent).0);
    match which {
        0 => case("quick_store_rebuild_begin", &[&frame], &[decoys as u64], makes(WORK)),
        1 => case("quick_store_rebuild_with_begin", &[&frame], &[object(m.at), decoys as u64], makes(WORK)),
        _ => case("quick_store_rebuild_ranked_begin", &[&frame, &marked], &[object(m.at), decoys as u64], makes(WORK)),
    }
    case("quick_rebuild_points", &[], &[object(WORK)], points(&asked));
    if !asked.is_empty() && got.is_ok() { random(took); }
    let said = d.answers(&asked);
    case("quick_rebuild_finish", &[&said], &[object(WORK)], number(&got, to));
    case("quick_rebuild_finish", &[&said], &[object(WORK)], None);
    ends(WORK);
    m.says();
    let o = Of { key, at: to, store: got.ok()? };
    o.says();
    Some(o)
}

/// A slot's tag and blob as a device with the key can write them: anything in it.
fn slot(z: &[u8], host: Option<&str>, plain: &[u8], nonce: u8) -> (String, String) {
    let hex = |b: &[u8]| b.iter().map(|b| format!("{b:02x}")).collect::<String>();
    let label = |of: &str| match host { Some(h) => format!("vulti/quick/host-{of}/v2:{h}"), None => format!("vulti/quick/{of}/v1") };
    let sealed = XChaCha20Poly1305::new((&hkdf(z, label("key").as_bytes())).into()).encrypt(XNonce::from_slice(&[nonce; 24]), plain).unwrap();
    (hex(&hkdf(z, label("tag").as_bytes())), hex(&[&[nonce; 24][..], &sealed].concat()))
}

const SLOTS: [&str; 24] = [
    "[]", "null", "{}", "[{}]", r#"[{"username":"a","password":"b"}]"#, r#"[{"username":"a","password":"b","totp":null,"new":[1]}]"#,
    r#"[{"username":"a","password":"b","totp":{"secret":"MZXW6YTB","issuer":"i","account":"c","digits":6,"period":30}}]"#,
    r#"[{"username":"a","password":"","totp":{"secret":"MZXW6YTB","issuer":"i","account":"c","digits":6,"period":30}}]"#,
    r#"[{"username":"a","password":"","totp":{"secret":"","issuer":"","account":"","digits":6,"period":30,"alone":true}}]"#,
    r#"[{"username":"a","password":1}]"#, r#"[{"username":"a","password":"b","recent":true,"home":"b.com","notes":"n"},{"username":"a"}]"#,
    r#"[{"username":"a","password":"b","recent":true,"home":"b.com","notes":"n"}]"#, r#"[{"username":"a","password":"b","notes":null}]"#,
    r#"[{"host":"h","username":"a","password":"b"}]"#, r#"[{"host":"h","username":"","password":"","file":"f.pdf"}]"#,
    r#"[{"host":"h","username":"","password":"","file":"f.pdf","id":"e","file_ref":{"label":"l","name":"n","mime":"m","size":3,"blob":"00","key":"11","folder":"f"}}]"#,
    r#"[{"host":"h","username":"u","password":"","card":{"holder":"u","number":"4"}},{"host":"x","username":"","password":"","item":{"kind":"wifi","fields":{"b":"2","a":"1"}}}]"#,
    r#"[{"host":"h","username":"","password":"","item":{"kind":"note","fields":{"b":2}}}]"#, r#"[{"host":"h","username":"","password":"","card":{"number":5}}]"#,
    r#"[{"host":"example.com","username":"ann@bank.com","password":"old","notes":"n","totp":{"secret":"MZXW6YTB","issuer":"","account":"","digits":6,"period":30,"piece":6}}]"#,
    r#"[{"username":"ann@bank.com","password":"old","notes":"n","passkey":{"rp_id":"example.com","credential_id":"0102","user_handle":"03","user_name":"u","private_key":"04"}}]"#,
    r#"[{"username":"bob","password":"","passkey":{"rp_id":"login.example.com","credential_id":"01","user_handle":"03","user_name":"u","user_display_name":"d","private_key":"","created_at":7}}]"#,
    "[", "",
];

fn damaged(r: &mut Rng, key: [u8; 32], at: u8) {
    let d = Dev::new(key, &[]);
    QuickStore::new().get(d.clone(), "example.com".into()).ok().unwrap();
    let z = d.answers(&d.asked())[8..40].to_vec();
    let one = |r: &mut Rng, host| {
        let json = r.pick(&SLOTS).as_bytes();
        let mut plain = [&(json.len() as u32).to_be_bytes()[..], json, &[0; 9]].concat();
        match r.below(12) { 0 => plain.truncate(r.below(9) as usize), 1 => plain[2] = 1, _ => {} }
        let (tag, mut blob) = slot(&z, host, &plain, r.next() as u8);
        match r.below(16) {
            0 => blob.truncate(*r.pick_of(&[0, 1, 46, 48, 78, 80, 81])),
            1 => blob = blob.to_uppercase(),
            2 => blob.replace_range(4..5, "g"),
            3 => { let i = r.below(blob.len() as u64) as usize; let c = if &blob[i..=i] == "0" { "1" } else { "0" }; blob.replace_range(i..=i, c) }
            4 => blob.push('0'),
            _ => {}
        }
        format!("\"{tag}\":\"{blob}\"")
    };
    let (host, name) = (one(r, Some("example.com")), one(r, None));
    let json = match r.below(6) { 0 => format!("{{\"slots\":{{{host}}}}}"), 1 => format!("{{\"v\":1,\"slots\":{{{name}}}}}"), _ => format!("{{\"slots\":{{{host},{name}}},\"v\":2}}") };
    let Some(o) = from_bytes(key, json.as_bytes(), at) else { panic!("a store that reads") };
    for (which, q) in [(0, "www.example.com"), (1, "example.com"), (1, "example"), (2, "example.com"), (2, "Example"), (3, "example.com"), (3, "login.example.com")] { let s = script(r, 1); o.look(which, q, &[], &s); }
    let c = credentials(r);
    let s = script(r, 2);
    o.save("example.com", r.chance(2).then_some("ann@bank.com"), &c, &s);
    ends(at);
}

fn from_bytes(key: [u8; 32], b: &[u8], at: u8) -> Option<Of> {
    let got = QuickStore::from_bytes(b.to_vec());
    case("quick_store_from_bytes", &[b], &[], number(&got, at));
    let o = Of { key, at, store: got.ok()? };
    o.says();
    Some(o)
}

fn credentials(r: &mut Rng) -> Credential {
    let pk = r.chance(4).then(|| { let mut p = passkey(r); if r.chance(3) { p.credential_id = vec![1, 2]; } if r.chance(9) { p.rp_id = site(r); } p });
    Credential {
        username: r.pick(&USERS).into(), password: if r.chance(if pk.is_some() { 2 } else { 9 }) { String::new() } else { some_text(r) }, totp: r.chance(3).then(|| code(r)),
        notes: some_text(r), passkey: pk, recent: r.chance(4), home: if r.chance(6) { site(r) } else { String::new() },
    }
}

/// `seal` in the order Blood has: of the points. A memo that is opened again has another each time.
fn sealed(u: &UnlockedVault, m: &QuickKeyMemo, own: &[u8], nonce: [u8; 24]) -> Option<Vec<u8>> {
    let forced = |m: &QuickKeyMemo, own: &[u8]| { FORCED.lock().unwrap().push_back(Some(nonce.to_vec())); m.seal(u, own.to_vec()) };
    let len = own.len() + 97 * m.count() as usize;
    let zeros = forced(&QuickKeyMemo::new(), &vec![0; len]);
    fresh();
    let mut m = QuickKeyMemo::open(u, own.to_vec(), forced(m, own));
    for _ in 0..2_000 {
        fresh();
        let s = forced(&m, own);
        // The same nonce: the two differ as what is in them does.
        let mut plain: Vec<u8> = s[24..28 + len].iter().zip(&zeros[24..]).map(|(a, b)| a ^ b).collect();
        for (a, b) in plain.iter_mut().zip((len as u32).to_be_bytes()) { *a ^= b; }
        let order: Vec<&[u8]> = plain[4 + own.len()..].chunks(97).collect();
        if order.windows(2).all(|w| w[0] < w[1]) { return Some(s) }
        m = QuickKeyMemo::open(u, own.to_vec(), s);
    }
    None
}

fn reopen(u: &(u8, Arc<UnlockedVault>), own: &[u8], s: &[u8], at: u8) -> Memo {
    let memo = QuickKeyMemo::open(&u.1, own.to_vec(), s.to_vec());
    case("quick_key_memo_open", &[own, s], &[object(u.0)], makes(at));
    let m = Memo { at, memo };
    m.says();
    m
}

/// "www.bank12.co.uk" -> "bank12".
fn sites_name(host: &str) -> String { host.split('.').find(|l| !["www", "login"].contains(l)).unwrap_or("").into() }

pub fn cases(r: &mut Rng, scale: u64) {
    // Two open vaults, 31 and 33.
    let mut open = vec![];
    for at in [30u8, 32] {
        let s = set(2, b"q", 0);
        let k = finalize(0, &s.sessions[0], &s.dealings, &s.parts[0], 10).unwrap();
        fresh();
        let v = create_vault_unlocked(&k).ok().unwrap();
        case("create_vault_unlocked", &[], &[object(10)], Some(F::default().u8(0).u64(object(at)).u64(object(at + 1)).0));
        open.push((at + 1, v.unlocked));
        for a in [0, 1, 2, 10] { ends(a); }
    }


    case("quick_store_new", &[], &[], makes(40));
    let none = Of { key: device(r), at: 40, store: QuickStore::new() };
    none.says();
    for b in ["", "{}", "[]", "{\"slots\":{}}", "{\"slots\":{},\"v\":1}", "{\"slots\":{},\"v\":4294967296}", "{\"slots\":{},\"v\":null}", "{\"slots\":{\"b\":\"\",\"a\":\"é\\n\"},\"x\":0}", "{\"slots\":{\"a\":1}}", "{\"slots\":{\"a\":\"1\",\"a\":\"2\"}}", "{\"slots\":{}} x", "{\"slots\":[]}"] {
        if from_bytes(none.key, b.as_bytes(), 41).is_some() { ends(41); }
    }
    for a in bad_answers() {
        for of in ["quick_store_get_finish", "quick_store_find_finish", "quick_store_find_with_files_finish"] { case(of, &[b"example.com", &a], &[object(40)], None); }
        case("quick_store_passkeys_finish", &[b"example.com", &[0; 4], &a], &[object(40)], None);
    }

    // Hundreds of sites, some of one name: the order of the slots and of a name's rows, and what a later rebuild keeps.
    for n in 0..scale {
        let key = device(r);
        let mut many: Vec<Entry> = crate::list::large(600).into_iter().map(|e| Entry { quick: true, ..e }).collect();
        for i in (0..600).step_by(7) { let e = many[(i * 5 + 3) % 600].clone(); many[i].alt_hosts = vec![e.host]; }
        for i in (0..600).step_by(5) { let h = many[i].host.replace(".com", ".org"); many[(i * 3 + 1) % 600].host = h; }
        let i = r.below(600) as usize;
        many.rotate_left(i);
        case("quick_key_operations", &[&F::default().entries(&many).0], &[], Some(F::default().u32(quick_key_operations(many.clone())).0));
        case("quick_key_memo_new", &[], &[], makes(50));
        let m = Memo { at: 50, memo: QuickKeyMemo::new() };
        let recent: Vec<String> = many.iter().step_by(9).map(|e| e.id.clone()).collect();
        let o = rebuild(r, key, 2, &m, &many, &recent, 16 - n as u32 % 16, &[], 42).unwrap();
        for i in 0..20 { let q = if i % 2 == 0 { many[i * 11].host.clone() } else { sites_name(&many[i * 13].host) }; o.look(if i % 2 == 0 { 0 } else { 2 }, &q, &[], &[]); }
        ends(42);
        // One more, as a save makes it.
        many.push(login(r, 900));
        if rebuild(r, key, 2, &m, &many, &recent, 3, &[], 42).is_some() { ends(42); }
        ends(50);
    }

    for n in 0..70 * scale {
        let key = device(r);
        let most = if n % 20 == 7 { 250 } else { 18 };
        let entries: Vec<Entry> = (0..r.below(most) as usize).map(|i| login(r, i)).collect();
        let recent: Vec<String> = (0..r.below(6)).map(|_| format!("e{}", r.below(18))).collect();
        let (frame, marked) = (F::default().entries(&entries).0, F::default().texts(&recent).0);
        for _ in 0..if most > 18 { 3 } else { 14 } {
            let q = query(r);
            case("quick_find_in_entries_ranked", &[&frame, &marked, q.as_bytes()], &[], many(quick_find_in_entries_ranked(entries.clone(), recent.clone(), q.clone()), found));
            let seen = if r.chance(3) { when(r) } else { entries.first().map_or(5, |e| e.updated_at.wrapping_sub(r.below(2))) };
            case("quick_key_operations", &[&frame], &[], Some(F::default().u32(quick_key_operations(entries.clone())).0));
            case("changed_since", &[&frame, &marked], &[seen], Some(F::default().u32(changed_since(entries.clone(), seen, recent.clone())).0));
        }
        let decoys = *r.pick_of(&[0u32, 0, 1, 7, 16, 17]);
        case("quick_key_memo_new", &[], &[], makes(50));
        let m = Memo { at: 50, memo: QuickKeyMemo::new() };
        m.says();
        let of = |r: &mut Rng| 1 + r.below(12);
        let (a, b) = (of(r), of(r));
        let s = script(r, a);
        if rebuild(r, key, 0, &m, &entries, &[], decoys, &s, 42).is_some() { ends(42); }
        // Refused somewhere, or not; the rest; all of it known; some gone and some new.
        let s = script(r, b);
        let which = 1 + r.below(2) as usize;
        if rebuild(r, key, which, &m, &entries, &recent, decoys, &s, 42).is_some() { ends(42); }
        let o = rebuild(r, key, 2, &m, &entries, &recent, decoys, &[], 42).unwrap();
        rebuild(r, key, 1, &m, &entries, &[], decoys, &[], 43).unwrap();
        ends(43);
        let mut other: Vec<Entry> = entries.iter().filter(|_| !r.chance(4)).cloned().collect();
        other.extend((0..r.below(5) as usize).map(|i| login(r, 300 + i)));
        let s = script(r, 3);
        if rebuild(r, key, 2, &m, &other, &recent, decoys, &s, 43).is_some() { ends(43); }

        // The memo sealed and opened.
        let own: Vec<u8> = (0..65).map(|_| r.next() as u8).collect();
        let u = &open[(n % 2) as usize];
        fresh();
        let s = m.memo.seal(&u.1, own.clone());
        fresh();
        let again = reopen(u, &own, &s, 51);
        if rebuild(r, key, 1, &again, &other, &[], 3, &[], 43).is_some() { ends(43); }
        ends(51);
        for i in 0..8 {
            let (mut x, mut p, mut v) = (s.clone(), own.clone(), u);
            match i { 0 => p[3] ^= 1, 1 => p = vec![], 2 => p.push(0), 3 => v = &open[1 - (n % 2) as usize], 4 => x = vec![], 5 => x.truncate(r.below(41) as usize), 6 => { let n = x.len() as u64; x.truncate(r.below(n) as usize) } _ => { let at = r.below(x.len() as u64) as usize; x[at] ^= 1; } }
            reopen(v, &p, &x, 51);
            ends(51);
        }
        // Byte for byte, of a few sites.
        let few: Vec<Entry> = entries.iter().take(r.below(4) as usize).map(|e| { let mut e = e.clone(); (e.host, e.item, e.file, e.passkey, e.quick, e.deleted, e.retired_at) = (r.pick(&SITES).into(), None, None, None, true, false, 0); e.alt_hosts.clear(); e }).collect();
        case("quick_key_memo_new", &[], &[], makes(52));
        let little = Memo { at: 52, memo: QuickKeyMemo::new() };
        rebuild(r, key, 1, &little, &few, &[], 0, &[], 43).unwrap();
        ends(43);
        let own = if r.chance(5) { vec![] } else { own };
        let nonce = [n as u8 ^ 0x5b; 24];
        if let Some(s) = sealed(&u.1, &little.memo, &own, nonce) { random(nonce.to_vec()); case("quick_key_memo_seal", &[&own], &[object(52), object(u.0)], Some(F::default().b(&s).0)); }
        fresh();
        little.memo.clear();
        case("quick_key_memo_clear", &[], &[object(52)], Some(vec![1]));
        little.says();
        ends(52); ends(50);

        // Found with the key what is found without it, and more.
        for _ in 0..24 { let (q, s) = (query(r), script(r, 1)); let which = r.below(3) as usize; o.look(which, &q, &[], &s); }
        let ids: Vec<Vec<u8>> = entries.iter().filter_map(|e| e.passkey.as_ref().map(|p| p.credential_id.clone())).collect();
        for q in ["example.com", "login.example.com", "a.okta.com", "10.0.0.1", " Example.com. ", "bank.co.uk"] {
            let mut allow = vec![];
            if r.chance(2) { allow.push(vec![1]); if !ids.is_empty() { allow.push(r.pick_of(&ids).clone()); } }
            let s = script(r, 1);
            o.look(3, q, &allow, &s);
        }
        for _ in 0..12 {
            let (h, c, s) = (site(r), credentials(r), script(r, 2));
            let was = r.pick(&USERS);
            o.save(&h, r.chance(2).then_some(was), &c, &s);
            o.look(2, &h, &[], &[]);
        }
        let b = o.store.to_bytes().ok().unwrap();
        from_bytes(key, &b, 44).unwrap();
        ends(44); ends(42);
        for _ in 0..10 { damaged(r, key, 45); }
    }

    // Cleared at a lock while the key is asked: the store is whole, and the memo has what came after.
    let key = device(r);
    let mk = |h: &str| Entry { id: h.into(), host: h.into(), password: "p".into(), quick: true, ..Default::default() };
    let all = [mk("example.com"), mk("github.com"), mk("okta.com")];
    case("quick_key_memo_new", &[], &[], makes(50));
    let m = Memo { at: 50, memo: QuickKeyMemo::new() };
    rebuild(r, key, 1, &m, &all[..2], &[], 0, &[], 42).unwrap(); ends(42);
    fresh();
    let d = Dev::new(key, &[]);
    let s = QuickStore::rebuild_with(d.clone(), m.memo.copy(), all.to_vec(), 0).ok().unwrap();
    let took = drawn();
    random([vec![1; 32], took.clone()].concat());
    case("quick_store_rebuild_with_begin", &[&F::default().entries(&all).0], &[object(50), 0], makes(WORK));
    case("quick_key_memo_clear", &[], &[object(50)], Some(vec![1]));
    random(took);
    case("quick_rebuild_finish", &[&d.answers(&d.asked())], &[object(WORK)], makes(42));
    Of { key, at: 42, store: s }.says();
    case("quick_key_memo_count", &[], &[object(50)], Some(F::default().u64(1).0));
    for a in [WORK, 42, 50] { ends(a); }

    // Fewer answers than points, and no word why.
    let c = credential(F::default(), &credentials(r)).0;
    for a in bad_answers() {
        case("quick_store_upsert_begin", &[b"example.com", &c], &[object(40)], makes(WORK));
        case("quick_save_finish", &[&a], &[object(WORK)], None);
        ends(WORK);
        random(vec![5; 32 + 24 * 4]);
        case("quick_store_rebuild_begin", &[&F::default().entries(&all[..2]).0], &[0], makes(WORK));
        case("quick_rebuild_finish", &[&a], &[object(WORK)], None);
        ends(WORK);
    }
    none.says();
    // Frames that are none, and objects that are not there or of another kind.
    let (e, z) = (F::default().entries(&all).0, F::default().bytes(&[]).u8(0).0);
    for bad in [&b""[..], &[1, 0, 0, 0], &[255; 9], &e[..e.len() - 1]] {
        case("quick_find_in_entries_ranked", &[bad, &[0; 4], b"x"], &[], None);
        case("changed_since", &[bad, &[0; 4]], &[0], None);
        case("quick_key_operations", &[bad], &[], None);
        case("quick_store_rebuild_begin", &[bad], &[0], None);
        case("quick_store_upsert_begin", &[b"x.com", bad], &[object(40)], None);
        case("quick_store_upsert_edit_begin", &[b"x.com", b"u", bad], &[object(40)], None);
        case("quick_store_passkeys_finish", &[b"x.com", bad, &z], &[object(40)], None);
    }
    case("quick_store_rebuild_begin", &[&[0; 4]], &[1 << 32], None);
    for of in ["quick_store_get_begin", "quick_store_find_begin", "quick_store_find_with_files_begin", "quick_store_passkeys_begin"] { case(of, &[&[0xff]], &[], None); }
    for bad in [object(200), 0, r.next(), object(31)] {
        for of in ["quick_store_to_bytes", "quick_save_points", "quick_rebuild_points", "quick_key_memo_count", "quick_key_memo_clear"] { closed(of, &[], &[bad]); }
        for of in ["quick_store_get_finish", "quick_store_find_finish", "quick_store_find_with_files_finish"] { closed(of, &[b"example.com", &z], &[bad]); }
        closed("quick_store_passkeys_finish", &[b"example.com", &[0; 4], &z], &[bad]);
        closed("quick_store_upsert_begin", &[b"x.com", &c], &[bad]);
        closed("quick_store_upsert_edit_begin", &[b"x.com", b"u", &c], &[bad]);
        for of in ["quick_save_finish", "quick_rebuild_finish"] { closed(of, &[&z], &[bad]); }
        closed("quick_store_rebuild_with_begin", &[&e], &[bad, 0]);
        closed("quick_store_rebuild_ranked_begin", &[&e, &[0; 4]], &[bad, 0]);
        closed("quick_key_memo_seal", &[b"k"], &[bad, object(31)]);
        if bad != object(31) { closed("quick_key_memo_open", &[b"k", b"s"], &[bad]); }
    }
    for a in [30, 31, 32, 33, 40] { ends(a); }
}

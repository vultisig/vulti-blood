//! The Rust side of the fuzzer (checks/fuzz/README.md). `fz_run` takes libFuzzer's bytes for one target, calls vulti-ffi with them
//! through the case helpers of mac/differential (build.rs opens and copies them), and gives driver.c the cases these made: which
//! function, which arguments, which random bytes, and what the Rust answered. Everything in here is made up; no real vault.
#![allow(dead_code, unused_imports, unused_variables, private_interfaces)]

include!(concat!(env!("OUT_DIR"), "/cases/mods.rs"));

use common::*;
use std::cell::RefCell;
use std::sync::{Arc, Mutex};
use vulti_core::quick::{DeviceKey, SoftwareDeviceKey};
use vulti_ffi::*;

pub static CASES: Mutex<Vec<u8>> = Mutex::new(Vec::new());

const NOW: u64 = 1_800_000_000;

/// What a target keeps between inputs, on both sides.
#[derive(Default)]
struct Fixed { slot: Option<(Arc<VaultSlot>, Vec<u8>)>, v: Option<log::V>, logs: Vec<Vec<u8>>, w: Option<activity::World>, u: Option<Arc<UnlockedVault>>, shares: Vec<Arc<KeyShare>>, key: Option<([u8; 32], Vec<u8>)>, soft: Option<Arc<SoftwareDeviceKey>>, author: Vec<u8>, head: Vec<u8> }

thread_local! { static FIXED: RefCell<Fixed> = RefCell::default(); }

/// The next piece of an input that has several: two bytes of length, then it; the last takes the rest.
struct Cut<'a>(&'a [u8]);
impl<'a> Cut<'a> {
    fn n(&mut self) -> usize { let n = self.0.iter().take(2).fold(0, |a, b| a << 8 | *b as usize); self.0 = &self.0[self.0.len().min(2)..]; n }
    fn byte(&mut self) -> u8 { let b = self.0.first().copied().unwrap_or(0); self.0 = &self.0[self.0.len().min(1)..]; b }
    fn next(&mut self) -> &'a [u8] { let n = self.n().min(self.0.len()); let (a, z) = self.0.split_at(n); self.0 = z; a }
    fn rest(self) -> &'a [u8] { self.0 }
}
/// Swift gives only UTF-8, so other bytes are made into it.
fn utf(b: &[u8]) -> String { String::from_utf8_lossy(b).into_owned() }
fn lines(b: &[u8]) -> Vec<String> { utf(b).split('\n').map(Into::into).collect() }

type Target = (&'static str, fn(&mut Fixed), fn(&Fixed, &[u8]), fn(&mut Rng) -> Vec<u8>);

fn nothing(_: &mut Fixed) {}
fn none(_: &mut Rng) -> Vec<u8> { vec![] }

const TARGETS: &[Target] = &[
    // -------------------------------------------- texts a person scans, types or pastes, and links
    ("otp", nothing, |_, b| {
        let t = utf(b); let s = t.as_str();
        case("parse_otpauth", &[s.as_bytes()], &[], or_error(parse_otpauth(s.into()), |f, t| f.totp(t)));
        case("totp_from_secret", &[s.as_bytes(), b"i", s.as_bytes()], &[], or_error(totp_from_secret(s.into(), "i".into(), s.into()), |f, t| f.totp(t)));
        case("totp_fixed_value", &[s.as_bytes()], &[], totp_fixed_value(s.into()).map(|t| F::default().totp(&t).0));
    }, none),
    ("transfer", nothing, |_, b| {
        codes::transfer(&utf(b));
        // The bytes inside a transfer code, wrapped as Google's app does: base64, percent signs for what a link may not hold.
        let code: String = String::from_utf8(slots::base64(b)).unwrap().replace('+', "%2B").replace('/', "%2F").replace('=', "%3D");
        codes::transfer(&format!("otpauth-migration://offline?data={code}"));
    }, none),
    ("wifi", nothing, |_, b| items::code_case(&utf(b)), none),
    ("barcode", nothing, |_, b| items::barcode_case(&utf(b)), none),
    ("printed", nothing, |_, b| { let l = lines(b); let at = l.len() / 2; items::printed_case(l[..at].to_vec(), l[at..].to_vec()); }, none),
    ("zone", nothing, |_, b| items::zone_case(&lines(b), 1_798_070_400), none),
    ("pairtext", nothing, |_, b| { let t = utf(b); let s = t.as_str(); pairing::offered(s); pairing::split(s); pairing::linked(s); }, none),
    ("text", nothing, |_, b| {
        let t = utf(b); let s = t.as_str();
        case("change_password_url", &[s.as_bytes()], &[], change_password_url(s.into()).map(|u| F::default().s(&u).0));
        case("folder_path", &[s.as_bytes()], &[], files::text(&folder_path(s.into())));
        case("normalize_vault_name", &[s.as_bytes()], &[], or_error(normalize_vault_name(s.into()), |f, s| f.s(s)));
        case("is_file_blob_id", &[s.as_bytes()], &[], Some(vec![is_file_blob_id(s.into()) as u8]));
        case("is_emergency_key", &[s.as_bytes()], &[], Some(vec![is_emergency_key(s.into()) as u8]));
        case("ssh_key_blob", &[s.as_bytes()], &[], ssh::blob(ssh_key_blob(s.into())));
    }, none),
    ("site", nothing, |_, b| {
        let mut c = Cut(b); let (a, z) = (utf(c.next()), utf(c.rest()));
        files::sites(&z);
        case("normalize_login_url", &[z.as_bytes(), a.as_bytes()], &[], normalize_login_url(z.clone(), a.clone()).map(|u| F::default().s(&u).0));
        let f = F::default().u8(1).s(&z).0;
        case("open_site_url", &[a.as_bytes(), &f], &[], open_site_url(a.clone(), Some(z.clone())).map(|u| F::default().s(&u).0));
    }, none),
    // -------------------------------------------- files a person imports
    ("codefile", nothing, |_, b| codes::export(b), none),
    ("csv", nothing, |_, b| {
        let (a, p) = imports::made(plan_password_import(Wiped(b.to_vec()), Wiped(vec![]), NOW), 0);
        case("plan_password_import", &[b, &F::default().u32(0).0], &[NOW], a);
        if let Some(p) = p { let mut r = Rng(1); imports::use_of(&mut r, 0, &p, &[]); }
    }, none),
    ("backuphead", nothing, |_, b| files::header(b), none),
    // -------------------------------------------- what the app has stored, and what a restore gives
    ("vault", nothing, |_, b| { opening::vault_of(1, b); }, none),
    ("share", nothing, |_, b| { if let Some(k) = key::opened(1, b) { key::asked(1, &k); } }, none),
    ("log", nothing, |_, b| { if let Some(l) = log::log_of(1, b) { log::log_says(1, &l); log::add(1, &l, b"some record"); log::log_says(1, &l); } }, none),
    ("quick", nothing, |_, b| {
        let mut key = [7; 32]; key[0] = 1;
        if let Some(o) = quick::from_bytes(key, b, 1) { for (which, q) in [(0, "example.com"), (1, "example"), (2, "example.com"), (3, "example.com")] { o.look(which, q, &[], &[]); } }
    }, none),
    ("activitybox", nothing, |_, b| { if let Some(x) = activity::box_at(1, b) { activity::box_says(1, &x); } }, none),
    ("hidden", nothing, |_, b| { if let Some(p) = emergency::picture_of(1, b) { emergency::picture(1, &p); } }, none),
    // -------------------------------------------- the SSH agent's socket
    ("ssh", nothing, |_, b| {
        let mut c = Cut(b); let (key, data) = (c.next(), c.rest());
        ssh::asked(b); ssh::body_length(b); ssh::describe(data, key);
        case("ssh_device_signature", &[b], &[], ssh::blob(ssh_device_signature(b.to_vec())));
        case("ssh_fingerprint", &[b], &[], files::text(&ssh_fingerprint(b.to_vec())));
        case("ssh_authorized_key", &[key, utf(data).as_bytes()], &[], ssh::line(ssh_authorized_key(key.to_vec(), utf(data))));
    }, none),
    // -------------------------------------------- a paired device
    ("sync", |f| { f.v = Some(log::a_vault(20)); let s = log::a_vault(22); let mut r = Rng(5); f.logs = (0..4).map(|i| log::json(&log::grown(&mut r, f.v.as_ref().unwrap(), &s, None, i))).collect(); }, |f, b| {
        log::messages(b); log::sketched(b);
        let mut c = Cut(b); let (which, max) = (c.byte(), c.byte()); let m = c.rest();
        let (v, l) = (f.v.as_ref().unwrap(), &f.logs[which as usize % f.logs.len()]);
        if let Some(l) = log::log_of(41, l) {
            let o = object(41);
            case("vault_log_delta_for", &[m], &[o], log::blob(&l.delta_for(m.to_vec())));
            let max = [0, 9000, 200, 20_000][max as usize % 4];
            case("vault_log_delta_parts_for", &[m], &[o, max], log::parts(&l.delta_parts_for(m.to_vec(), max)));
            case("vault_log_delta_parts_for_sketch", &[m], &[o, max], log::parts(&l.delta_parts_for_sketch(m.to_vec(), max)));
        }
        log::applied(v, l, m);
        if let Ok(plain) = unpack_sync(m.to_vec()) { if plain != m { log::applied(v, l, &plain); } }
    }, |r| { let n = r.below(4); let mut o = vec![r.below(4) as u8, r.below(4) as u8]; FIXED.with_borrow(|f| {
        let (l, m) = (VaultLog::from_bytes(f.logs[n as usize].clone()).unwrap(), VaultLog::from_bytes(f.logs[(n as usize + 1) % 4].clone()).unwrap());
        let (s, d) = (m.summary().unwrap(), l.delta_for(m.summary().unwrap()).unwrap());
        o.extend(match r.below(5) { 0 => s, 1 => d, 2 => pack_summary(s), 3 => pack_delta(d), _ => m.sketch() }); }); o }),
    // A record that the vault's own devices wrote: its body, tagged as they do.
    ("record", |f| { let v = log::a_vault(20); f.u = Some(v.session(24)); f.v = Some(v); }, |f, b| {
        let v = f.v.as_ref().unwrap(); let t = utf(b);
        let l = VaultLog::new();
        case("vault_log_new", &[], &[], makes(41));
        for (i, one) in t.split('\u{1e}').take(4).enumerate() { let s = v.record(one, true); log::fresh(); log::add(41, &l, &s); }
        log::fresh();
        reconcile_case(20, v, f.u.as_ref().unwrap(), &l, NOW);
    }, |r| { let mut e = entries::entry(r); if r.chance(4) { e = activity::odd_record(r); } vulti_entry_json(&e) }),
    ("package", device, |f, b| { let (key, public) = f.key.as_ref().unwrap(); pairing::open_package(key, None, public, &sealed_to(public, b, b"vulti/device-package/v1")); },
        |r| { let n = r.below(4); let e: Vec<Entry> = (0..n).map(|_| pairing::kept(r)).collect(); let p = DevicePackage { mark: "0123456789abcdef".into(), seq: r.below(99), entries: e, recent: vec!["e1".into()] };
            let mut key = [7; 32]; key[0] = 1; let public = sharing::long(&SoftwareDeviceKey::from_bytes(key).unwrap());
            pairing::vulti_core_open(&key, &seal_device_package(public, p).unwrap(), b"vulti/device-package/v1").into_bytes() }),
    ("note", device, |f, b| { let (key, public) = f.key.as_ref().unwrap(); pairing::open_note(key, None, public, &sealed_to(public, b, b"vulti/share/v1")); },
        |r| { let n = UnsyncedNote { site: entries::some_text(r), username: entries::some_text(r), kind: r.pick(&["add", "edit", "passkey", "file", ""]).into(), at: r.next() >> r.below(64), by: entries::some_text(r) };
            let mut key = [7; 32]; key[0] = 1; let public = sharing::long(&SoftwareDeviceKey::from_bytes(key).unwrap());
            pairing::vulti_core_open(&key, &seal_unsynced_note(public, n).unwrap(), b"vulti/share/v1").into_bytes() }),
    ("shared", device, |f, b| { let public = &f.key.as_ref().unwrap().1; sharing::open(f.soft.as_ref().unwrap(), None, public, &sealed_to(public, b, b"vulti/share/v1")); }, |r| sharing::package_json(r, &[1, 2, 3]).into_bytes()),
    ("backup", |f| { let w = activity::world(2); f.u = Some(activity::session(&w)); f.author = activity::mac(&activity::mac(&[0; 32], &[&w.m]), &[b"vulti/author-key/v3", &[1]]);
        let l = VaultLog::new(); let a = activity::Ask { at: 31, u: f.u.as_ref().unwrap(), vat: 30, v: &w.v };
        f.head = a.u.backup_header(a.v, &w.k[0], &l, vec![], false, NOW).unwrap_or_default(); fresh(); f.w = Some(w); }, |f, b| {
        let w = f.w.as_ref().unwrap(); let a = activity::Ask { at: 31, u: f.u.as_ref().unwrap(), vat: 30, v: &w.v };
        let body = utf(b);
        activity::open_backup(&a, &activity::forged(w, &f.head, &body, Some(activity::hexed(&activity::mac(&f.author, &[body.as_bytes()])))));
        activity::open_backup(&a, b);
    }, |r| FIXED.with_borrow(|f| { let v = sessions::text(&f.w.as_ref().unwrap().v.to_bytes().unwrap()); format!("{{\"created_at\":7,\"vault\":{v},\"log\":{{\"records\":{{}},\"retired\":{{}}}},\"with_files\":true,\"blobs\":[{{\"id\":\"{}\",\"size\":9}}]}}", "ab".repeat(32)).into_bytes() })),
    // The second device's piece of an unlock, and the public shares beside it: either is the input's.
    ("unlock", |f| f.v = Some(log::a_vault(20)), |f, b| {
        let v = f.v.as_ref().unwrap(); let mut c = Cut(b); let which = c.byte(); let m = c.rest().to_vec();
        let (mut public, mut parts) = (v.shares.clone(), v.partials.clone());
        match which % 4 { 0 => public = m, 1 => parts[1] = m, 2 => parts.push(m), _ => parts = vec![m] }
        let got = v.v.unlock(public.clone(), parts.clone());
        case("vault_unlock", &[&public, &sessions::list(&parts)], &[object(20)], sessions::made(&got, 90));
        if let Ok(u) = &got { activity::tag(90, u); }
    }, |r| { let n = r.below(4) as u8; FIXED.with_borrow(|f| { let v = f.v.as_ref().unwrap(); let mut o = vec![n]; o.extend(if n == 0 { &v.shares } else { &v.partials[r.below(2) as usize] }); o }) }),
    // A slot's file as it lies on the disk, and one that opens on anything.
    ("slot", |f| { let mut key = [7; 32]; key[0] = 1; f.slot = slots::slot(1, key, Some("main"), &[]); fresh(); }, |f, b| {
        let (s, _) = f.slot.as_ref().unwrap();
        slots::open(1, s, b); slots::seal(1, s, b);
        let mut c = Cut(b); let (x, y) = (c.next().to_vec(), c.next().to_vec()); slots::seal_log(1, s, &x, &y, c.rest());
        fresh(); case("vault_slot_seal", &[b"a state"], &[object(1)], slots::blob(&s.seal(b"a state".to_vec())));
        let mut sealed = s.seal(b"a state".to_vec()).unwrap(); fresh();
        for t in b.chunks_exact(3).take(3) { let at = (t[0] as usize) << 8 | t[1] as usize; let n = sealed.len(); sealed[at % n] ^= t[2]; }
        slots::open(1, s, &sealed);
    }, |r| { let n = r.below(400) as usize; (0..n).map(|_| r.next() as u8).collect() }),
    // -------------------------------------------- the pairing handshake, by whoever saw the code or answers first
    ("handshake", nothing, |_, b| {
        let mut c = Cut(b); let which = c.byte();
        let (a, z) = (pairing::Person::new(), pairing::Person::new());
        fresh();
        match which % 3 {
            0 => { if let Some(i) = pairing::initiator(1, which as usize / 3 % 6, &a) { pairing::finish(1, &i, &a, c.rest(), &None, 2); } }
            1 => { pairing::respond(&utf(c.rest()), &z, &None, 2); }
            // An honest code and answer, changed: byte pairs of place and what to add.
            _ => if let Some(i) = pairing::initiator(1, 0, &a) { if let Some(w) = pairing::respond(&i.qr(), &z, &None, 2) {
                let flips = c.next(); let turn = |mut m: Vec<u8>, f: &[u8]| { for x in f.chunks_exact(3) { let at = (x[0] as usize) << 8 | x[1] as usize; if m.is_empty() { break; } let n = m.len(); m[at % n] ^= x[2]; } m };
                if let Some(g) = pairing::finish(1, &i, &a, &turn(w.response(), flips), &None, 3) {
                    if let Some(s) = pairing::complete(2, &w, &turn(g.finish_message.clone(), c.next()), 4) { // A session goes on: what a stranger says, then honest messages both ways, one of them late and one twice.
                        pairing::open(4, &s, c.0);
                        let (one, two) = (pairing::seal(3, &g.session, c.0), pairing::seal(3, &g.session, b"two"));
                        pairing::open(4, &s, &two); pairing::open(4, &s, &one); pairing::open(4, &s, &two); pairing::open(4, &s, &one);
                        let back = pairing::seal(4, &s, c.0); pairing::open(3, &g.session, &back); pairing::open(3, &g.session, c.0); }
                }
            } }
        }
    }, |r| { let mut v = vec![r.below(18) as u8]; if v[0] % 3 == 1 { v.extend(pairing::initiator(1, 0, &pairing::Person::new()).unwrap().qr().bytes()); } else { v.extend([0, 0, 0, 0]); v.extend((0..r.below(1300)).map(|_| r.next() as u8)); } v }),
    // Making a vault and adding devices: what other devices deal.
    ("dealing", |f| { let w = activity::world(2); f.shares = w.k.clone(); f.logs = vec![f.shares[0].public_shares().unwrap()]; }, |f, b| {
        let mut c = Cut(b); let (which, a, z) = (c.byte() as usize, c.byte(), c.byte());
        let (public, members, one) = (c.next(), c.next(), c.next()); let part = c.next(); let two = c.rest();
        let mine: sessions::Mine = [(a, part.to_vec()), (z, two.to_vec())].into();
        let public = if public.is_empty() { &f.logs[0][..] } else { public };
        let k = sessions::last(which % 4, a, public, members, &[one.to_vec(), two.to_vec()], &mine, 1);
        cosign::finish(2, a, public, &[one.to_vec(), two.to_vec()]);
        case("verify_holds_share", &[one, two], &[object(10)], cosign::id_of(verify_holds_share(&f.shares[0], one.to_vec(), two.to_vec())));
    }, |r| { let s = sessions::set(2, b"x", 200); CASES.lock().unwrap().clear();
        let put = |o: &mut Vec<u8>, b: &[u8]| { o.extend((b.len() as u16).to_be_bytes()); o.extend(b); };
        let mut o = vec![r.below(4) as u8, 1, 2]; put(&mut o, &[]); put(&mut o, &[1, 2, 3]); put(&mut o, &s.dealings[0]); put(&mut o, s.parts[0].values().next().map_or(&[][..], |v| v)); o.extend(&s.dealings[1]); o }),
];

fn fresh() { GIVEN.lock().unwrap().1.clear(); }
fn device(f: &mut Fixed) {
    let mut key = [7; 32]; key[0] = 1;
    let soft = SoftwareDeviceKey::from_bytes(key).unwrap();
    f.key = Some((key, sharing::long(&soft)));
    f.soft = Some(Arc::new(soft));
}
/// Sealed as an honest program seals it, whatever is in it.
fn sealed_to(public: &[u8], plain: &[u8], aad: &[u8]) -> Vec<u8> {
    let s = vulti_core::seal::seal(&vulti_core::PublicKey::from_sec1_bytes(public).unwrap(), plain, aad, &mut vulti_core::rng::OsRng).unwrap();
    fresh();
    s
}
fn vulti_entry_json(e: &Entry) -> Vec<u8> { serde_json::to_vec(&vulti_core::vault::Entry::from(e.clone())).unwrap() }
/// `u`: one session for all inputs, in place 24: to unlock for each took half the time.
fn reconcile_case(at: u8, v: &log::V, u: &Arc<UnlockedVault>, l: &VaultLog, now: u64) {
    // Of two versions with one date the Rust takes the one its hash map gives last: it answers differently from run to run.
    if !reconcile::steady_reconcile(v, l, now) { fresh(); return; }
    fresh();
    reconcile::reconcile(reconcile::On { u: (24, u), v: (at, &v.v) }, (41, l), now).ok();
    log::log_says(41, l);
}

#[no_mangle]
pub extern "C" fn fz_names() { for t in TARGETS { eprintln!("  {}", t.0); } }

/// `data` null: the fixed part; with `FZ_SEEDS=<folder>:<how many>`, seeds of the target's own as well.
///
/// # Safety
/// `target` is a C text, `data` null or `len` bytes, `cases` a place for a pointer that lives until the next call.
#[no_mangle]
pub unsafe extern "C" fn fz_run(target: *const std::ffi::c_char, data: *const u8, len: usize, cases: *mut *const u8) -> usize {
    static LAST: Mutex<Vec<u8>> = Mutex::new(Vec::new());
    let name = std::ffi::CStr::from_ptr(target).to_str().unwrap();
    let Some(t) = TARGETS.iter().find(|t| t.0 == name) else { eprintln!("no target {name}"); fz_names(); std::process::exit(2) };
    // The same draws for the same input, whatever came before it.
    { let mut g = GIVEN.lock().unwrap(); g.0 = (1 << 20) + 1; g.1.clear(); }
    CASES.lock().unwrap_or_else(|e| e.into_inner()).clear();
    if data.is_null() {
        let _ = std::collections::HashMap::<u8, u8>::new();
        fresh();
        FIXED.with_borrow_mut(|f| t.1(f));
        let kept = CASES.lock().unwrap().clone();
        if let Some((dir, n)) = std::env::var("FZ_SEEDS").ok().as_deref().and_then(|s| s.rsplit_once(':')) {
            let mut r = Rng(9);
            for i in 0..n.parse::<u32>().unwrap() { let b = t.3(&mut r); if !b.is_empty() { std::fs::write(format!("{dir}/own-{i:05}"), b).unwrap(); } }
            std::process::exit(0);
        }
        *CASES.lock().unwrap() = kept;
    } else {
        let input = if len == 0 { &[][..] } else { std::slice::from_raw_parts(data, len) };
        // A panic goes through the core: vulti-ffi would hand it to Swift as an error of its own. Named, and looked at by a person.
        let ran = std::panic::catch_unwind(|| FIXED.with_borrow(|f| t.2(f, input)));
        if ran.is_err() { eprintln!("FINDING {name}: the Rust side panicked"); std::process::abort(); }
    }
    let mut last = LAST.lock().unwrap();
    std::mem::swap(&mut *last, &mut *CASES.lock().unwrap());
    *cases = last.as_ptr();
    last.len()
}

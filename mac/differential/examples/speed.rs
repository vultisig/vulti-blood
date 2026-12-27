//! What the app's calls cost: the Blood library's exports beside vulti-ffi's functions, on the same made-up input.
//!
//!     mac/differential/speed.sh <folder of blood-ffi/build.sh -o> [part of a name]
//!
//! Blood: from frames that are ready to the frame of the answer. Rust: from owned arguments to the owned answer, WITHOUT
//! what UniFFI adds on both sides of it in the app, so the comparison favours the Rust. Each side in turns, 21 rounds of a
//! few milliseconds or more (5 when one is slow); the median of each. Prints a table.
//!
//! `memory make <file> <logins>` writes a vault, and `memory rust <file>` or `memory blood <file>`, each in a process of its
//! own, opens it as the app does and prints what the process holds after each step (Linux: VmRSS and VmHWM).
use std::collections::{BTreeMap, HashMap};
use std::hint::black_box;
use std::sync::Arc;
use std::time::Instant;
use vulti_ffi::*;

#[path = "../src/common.rs"]
#[allow(dead_code)]
mod common;
#[path = "../src/entries.rs"]
#[allow(dead_code)]
mod entries;
#[path = "../src/slice.rs"]
#[allow(dead_code)]
mod slice;
#[path = "../src/key.rs"]
#[allow(dead_code)]
mod key;
#[path = "../src/sessions.rs"]
#[allow(dead_code)]
mod sessions;
#[path = "../src/list.rs"]
#[allow(dead_code)]
mod list_cases;
use common::{Rng, F};

extern "C" {
    fn blood_op(name: *const std::ffi::c_char) -> i32;
    fn blood_call(op: i32, a: *const *const u8, n: *const usize, x: *const u64, out: *mut u8, cap: usize) -> i32;
    fn vulti_blood_thread_enter() -> i32;
}

const ROOM: usize = 1 << 28;
static mut OUT: Vec<u8> = Vec::new();
#[derive(Clone, Copy)]
struct B(i32);
/// The library's function of this name. Found once: Swift calls it straight.
fn b(name: &'static str) -> B {
    static mut FOUND: [(*const u8, i32); 256] = [(std::ptr::null(), 0); 256];
    let at = name.as_ptr() as usize % 251;
    #[allow(static_mut_refs)]
    unsafe { if FOUND[at].0 != name.as_ptr() { FOUND[at] = (name.as_ptr(), found(name)); } B(FOUND[at].1) }
}
fn found(name: &str) -> i32 { let n = std::ffi::CString::new(name).unwrap(); let op = unsafe { blood_op(n.as_ptr()) }; assert!(op >= 0, "no {name}"); op }
impl B {
    fn raw(self, s: &[&[u8]], x: &[u64]) -> usize { self.with(s, x, 0) }
    /// As Swift asks (VBRuntime.swift): room for 1 MB, or as much as `room` where the schema says so, and four times as
    /// much each time it is too small. A call that finds that out at its end is made, and paid, several times.
    fn with(self, s: &[&[u8]], x: &[u64], room: usize) -> usize {
        let mut cap = (1 << 20).max(room);
        // On the stack: a list made for each call would count as Blood's time.
        let (mut a, mut n) = ([std::ptr::null(); 6], [0; 6]);
        for (i, s) in s.iter().enumerate() { a[i] = s.as_ptr(); n[i] = s.len(); }
        #[allow(static_mut_refs)]
        let got = loop {
            // Swift keeps a buffer of up to 4 MB; a larger one is new for each call. Neither writes zeros into it.
            unsafe { if cap > 4 << 20 || OUT.len() < cap { OUT = Vec::new(); OUT = Vec::with_capacity(cap); OUT.set_len(cap); } }
            let got = unsafe { blood_call(self.0, a.as_ptr(), n.as_ptr(), x.as_ptr(), OUT.as_mut_ptr(), cap) };
            if got != -2 || cap >= ROOM { break got; }
            cap = (cap * 4).min(ROOM);
        };
        assert!(got > 0, "refused: {got}");
        got as usize
    }
    /// The answer of a call that throws: past its u8 0.
    fn ok(self, s: &[&[u8]], x: &[u64]) -> Vec<u8> { let n = self.raw(s, x); #[allow(static_mut_refs)] let o = unsafe { &OUT[..n] }; assert_eq!(o[0], 0); o[1..].to_vec() }
    fn bytes(self, s: &[&[u8]], x: &[u64]) -> Vec<u8> { self.ok(s, x)[4..].to_vec() }
    fn number(self, s: &[&[u8]], x: &[u64]) -> u64 { u64::from_le_bytes(self.ok(s, x)[..8].try_into().unwrap()) }
}
fn end(h: u64) { b("object_end").raw(&[], &[h]); }
fn list(all: &[Vec<u8>]) -> Vec<u8> { all.iter().fold(F::default().u32(all.len() as u32), |f, b| f.b(b)).0 }

struct Table { only: Option<String>, over: Vec<String> }
impl Table {
    /// As `row`, of something that needs what `made` makes, each time anew and not timed: the end of an object.
    fn after<R, L>(&mut self, name: &str, mut rust_made: impl FnMut() -> R, mut rust: impl FnMut(R), mut blood_made: impl FnMut() -> L, mut blood: impl FnMut(L)) {
        if self.only.as_ref().is_some_and(|o| !name.contains(o.as_str())) { return; }
        fn run<T>(made: &mut impl FnMut() -> T, f: &mut impl FnMut(T)) -> f64 { let x = made(); let t = Instant::now(); f(x); t.elapsed().as_secs_f64() * 1e6 }
        let (mut r, mut l) = (vec![], vec![]);
        let t = Instant::now();
        while r.len() < 5 || r.len() < 201 && t.elapsed().as_secs() < 4 { r.push(run(&mut rust_made, &mut rust)); l.push(run(&mut blood_made, &mut blood)); }
        r.sort_by(f64::total_cmp); l.sort_by(f64::total_cmp);
        let (r, l) = (r[r.len() / 2], l[l.len() / 2]);
        println!("| {name} | {r:.2} | {l:.2} | {:.2} |", l / r);
        if l > r { self.over.push(format!("{name} {:.2}", l / r)); }
    }
    fn row(&mut self, name: &str, rust: &mut dyn FnMut(), blood: &mut dyn FnMut()) {
        if self.only.as_ref().is_some_and(|o| !name.contains(o.as_str())) { return; }
        fn run(f: &mut dyn FnMut(), n: u32) -> f64 { let t = Instant::now(); for _ in 0..n { f(); } t.elapsed().as_secs_f64() * 1e6 / n as f64 }
        run(rust, 1); run(blood, 1);
        let mut n = 1; while run(rust, n) * (n as f64) < 3000.0 { n *= 2; }
        let rounds = if run(rust, 1).max(run(blood, 1)) > 50_000.0 { 5 } else { 21 };
        let (mut r, mut l) = (vec![], vec![]);
        for _ in 0..rounds { r.push(run(rust, n)); l.push(run(blood, n)); }
        r.sort_by(f64::total_cmp); l.sort_by(f64::total_cmp);
        let (r, l) = (r[rounds / 2], l[rounds / 2]);
        println!("| {name} | {r:.2} | {l:.2} | {:.2} |", l / r);
        if l > r { self.over.push(format!("{name} {:.2}", l / r)); }
    }
}

fn vault(kind: usize) -> Vec<Arc<KeyShare>> {
    let ids = [[1u8, 2, 3], [1, 2, 4], [1, 4, 5]][kind];
    let all: Vec<_> = ids.iter().map(|i| [SetupSession::new, SetupSession::two_devices, SetupSession::one_device][kind](*i, b"speed".to_vec()).unwrap()).collect();
    let d: Vec<_> = all.iter().map(|s| s.dealing().unwrap()).collect();
    all.iter().zip(ids).map(|(s, me)| s.finalize(d.clone(), all.iter().zip(ids).map(|(o, from)| (from, o.share_for(me).unwrap())).collect()).unwrap()).collect()
}

/// A device's key, asked before the clock runs: what a real one takes is not the core's.
#[derive(Default)]
struct Known(HashMap<Vec<u8>, Vec<u8>>);
impl DeviceKeyProvider for Known {
    fn ecdh(&self, peer: Vec<u8>) -> Result<Vec<u8>, VultiError> { Ok(self.0[&peer].clone()) }
}
/// `KeyAnswers` to the points in the answer of a `_begin`.
fn answers(k: &vulti_core::quick::SoftwareDeviceKey, points: &[u8], all: &mut Known) -> Vec<u8> {
    let n = u32::from_le_bytes(points[..4].try_into().unwrap());
    let (mut at, mut f) = (4, F::default().u32(n));
    for _ in 0..n {
        let l = u32::from_le_bytes(points[at..at + 4].try_into().unwrap()) as usize;
        let p = &points[at + 4..at + 4 + l];
        at += 4 + l;
        let z = vulti_core::quick::DeviceKey::ecdh(k, &vulti_core::PublicKey::from_sec1_bytes(p).unwrap()).unwrap().to_vec();
        f = f.b(&z);
        all.0.insert(p.to_vec(), z);
    }
    f.u8(0).0
}
struct Me(vulti_core::pairing::SoftwareIdentity);
impl Me { fn seed(&self) -> Vec<u8> { use vulti_core::pairing::IdentityKey; self.0.pq().unwrap().seed().to_vec() } }
impl IdentityKeyProvider for Me {
    fn public_key(&self) -> Result<Vec<u8>, VultiError> { use p384::elliptic_curve::sec1::ToSec1Point; use vulti_core::pairing::IdentityKey; Ok(self.0.public_key().unwrap().to_sec1_point(false).as_bytes().to_vec()) }
    fn pq_seed(&self) -> Result<Vec<u8>, VultiError> { Ok(self.seed()) }
    fn sign(&self, m: Vec<u8>) -> Result<Vec<u8>, VultiError> { use vulti_core::pairing::IdentityKey; Ok(self.0.sign(&m).unwrap()) }
}

/// What this process holds, and the most it held since the last time it was asked; KB.
fn held(step: &str, first: &mut u64) {
    let s = std::fs::read_to_string("/proc/self/status").unwrap();
    let of = |k: &str| s.lines().find_map(|l| l.strip_prefix(k)).unwrap().trim().trim_end_matches(" kB").trim().parse::<u64>().unwrap();
    let (now, most) = (of("VmRSS:"), of("VmHWM:"));
    if *first == 0 { *first = now; }
    // What is freed but not given back to the system goes: near to what is in use.
    extern "C" { fn malloc_trim(pad: usize) -> i32; }
    let used = if std::env::var("TRIM").is_ok() { unsafe { malloc_trim(0) }; let s = std::fs::read_to_string("/proc/self/status").unwrap(); s.lines().find_map(|l| l.strip_prefix("VmRSS:")).unwrap().trim().trim_end_matches(" kB").trim().parse::<u64>().unwrap() } else { now };
    let mb = |x: u64| (x as f64 - *first as f64) / 1024.0;
    println!("| {step} | {:.1} | {:.1} | {:.1} |", mb(now), mb(most), mb(used));
    std::fs::write("/proc/self/clear_refs", "5").unwrap();
}

fn memory() {
    const NOW: u64 = 1_800_000_000;
    let a: Vec<String> = std::env::args().collect();
    if a[2] == "make" {
        let rk = vault(0);
        let made = create_vault_unlocked(&rk[0]).unwrap();
        let ask = made.vault.unlock_challenge().unwrap();
        let l = VaultLog::new();
        for e in list_cases::large(a[4].parse().unwrap()) { l.add(made.vault.seal_entry(Entry { quick: true, ..e }).unwrap()); }
        let parts = [made.vault.to_bytes().unwrap(), rk[0].public_shares().unwrap(), rk[0].partial_unlock(ask.clone()).unwrap(), rk[1].partial_unlock(ask).unwrap(), l.to_bytes().unwrap()];
        return std::fs::write(&a[3], list(&parts)).unwrap();
    }
    let all = std::fs::read(&a[3]).unwrap();
    let (mut at, mut p) = (4, vec![]);
    while at < all.len() { let n = u32::from_le_bytes(all[at..at + 4].try_into().unwrap()) as usize; p.push(&all[at + 4..at + 4 + n]); at += 4 + n; }
    let shares = [p[2].to_vec(), p[3].to_vec()];
    let mut first = 0;
    println!("| {}, MB more than at the start | now | the most in this step | now, with free memory given back (TRIM=1) |\n|---|--:|--:|--:|", a[2]);
    held("start: the slot's bytes are in memory", &mut first);
    if a[2] == "rust" {
        let v = Vault::from_bytes(p[0].to_vec()).unwrap();
        let l = VaultLog::from_bytes(p[4].to_vec()).unwrap();
        held("the log read", &mut first);
        let u = v.unlock(p[1].to_vec(), shares.to_vec()).unwrap();
        held("unlocked", &mut first);
        let c = u.reconcile(&v, &l, NOW).unwrap();
        held("the first reconcile, its answer held", &mut first);
        let i = entry_index(c.list, HashMap::new()).unwrap();
        held("the list's index", &mut first);
        drop(c);
        held("at rest: the answer let go", &mut first);
        black_box(u.reconcile(&v, &l, NOW).unwrap());
        held("a reconcile again, its answer let go", &mut first);
        drop(i); drop(u);
        held("locked: the session ended", &mut first);
        drop(l); drop(v);
        held("the log and the vault ended", &mut first);
    } else {
        let v = b("vault_from_bytes").number(&[p[0]], &[]);
        let l = b("vault_log_from_bytes").number(&[p[4]], &[]);
        held("the log read", &mut first);
        let u = b("vault_unlock").number(&[p[1], &list(&shares)], &[v]);
        held("unlocked", &mut first);
        let n = b("unlocked_vault_reconcile").raw(&[], &[u, v, l, NOW]);
        held("the first reconcile, its answer held", &mut first);
        #[allow(static_mut_refs)]
        let list_of = unsafe { u64::from_le_bytes(OUT[n - 8..n].try_into().unwrap()) };
        let i = b("entry_index").number(&[&[0; 4]], &[list_of]);
        held("the list's index", &mut first);
        // Swift gives back a buffer that grew past 4 MB.
        #[allow(static_mut_refs)]
        unsafe { OUT = Vec::with_capacity(1 << 20); OUT.set_len(1 << 20); }
        held("at rest: the answer let go", &mut first);
        b("unlocked_vault_reconcile").raw(&[], &[u, v, l, NOW]);
        #[allow(static_mut_refs)]
        unsafe { OUT = Vec::with_capacity(1 << 20); OUT.set_len(1 << 20); }
        held("a reconcile again, its answer let go", &mut first);
        end(i); end(u);
        held("locked: the session ended", &mut first);
        end(l); end(v);
        held("the log and the vault ended", &mut first);
    }
}

fn main() {
    #[allow(static_mut_refs)]
    unsafe { assert!(vulti_blood_thread_enter() >= 0); OUT = vec![0; 1 << 20]; }
    if std::env::args().nth(1).as_deref() == Some("memory") { return memory(); }
    let mut t = Table { only: std::env::args().nth(1), over: vec![] };
    let mut r = Rng(7);
    println!("| Call | Rust µs | Blood µs | Blood / Rust |\n|---|--:|--:|--:|");

    // Codes, passwords, health.
    let code = totp_from_secret("GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ".into(), "Bank".into(), "a@b.c".into()).unwrap();
    let f = F::default().totp(&code).0;
    t.row("totpCode", &mut || { black_box(totp_code(code.clone(), 1_800_000_000).unwrap()); }, &mut || { b("totp_code").raw(&[&f], &[1_800_000_000]); });
    let uri = "otpauth://totp/Bank:a%40b.c?secret=GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ&issuer=Bank";
    t.row("parseOtpauth", &mut || { black_box(parse_otpauth(uri.into()).unwrap()); }, &mut || { b("parse_otpauth").raw(&[uri.as_bytes()], &[]); });
    let style = || PasswordStyle { words: 3, digits: true, special: true };
    t.row("generatePassword", &mut || { black_box(generate_password(style()).unwrap()); }, &mut || { b("generate_password").raw(&[], &[3, 1, 1]); });
    let all: Vec<Entry> = (0..1000).map(|i| { let mut e = entries::entry(&mut r); e.id = format!("id{i}"); e.deleted = false; e.passkey = None; e }).collect();
    let health = all.iter().fold(F::default().u32(1000), |f, e| {
        f.s(&e.id).s(&e.host).s(&e.username).s(&e.password).u64(e.created_at).u64(e.updated_at).bit(e.deleted).u64(e.retired_at)
            .bit(e.file.is_some()).bit(e.totp.is_some() || e.owner_code).bit(e.second_factor.is_some()).some(&e.password_history.first().map(|p| p.replaced_at), |f, n| f.u64(*n))
    }).0;
    t.row("passwordHealth, 1,000 logins", &mut || { black_box(password_health(all.clone(), 1_800_000_000, HashMap::new(), vec![])); },
        &mut || { b("password_health").raw(&[&health, &[0; 4], &[0; 4]], &[1_800_000_000]); });
    let whole = F::default().entries(&all).0;
    t.row("loginsCsv, 1,000 logins", &mut || { black_box(logins_csv(all.clone())); }, &mut || { b("logins_csv").with(&[&whole], &[], whole.len()); });

    // Sites and files.
    // Calls that write over their stack, since they are given a password, a code or a vault's name.
    t.row("newLogin", &mut || { black_box(new_login("bank.com".into(), "ann".into(), "a password".into(), "a note".into(), true, None, "".into(), 5)); },
        &mut || { b("new_login").raw(&[b"bank.com", b"ann", b"a password", b"a note", &[0], b""], &[1, 5]); });
    t.row("totpFromSecret", &mut || { black_box(totp_from_secret("GEZDGNBVGY3TQOJQ".into(), "Bank".into(), "ann".into()).unwrap()); }, &mut || { b("totp_from_secret").raw(&[b"GEZDGNBVGY3TQOJQ", b"Bank", b"ann"], &[]); });
    t.row("normalizeVaultName", &mut || { black_box(normalize_vault_name("My Vault".into()).unwrap()); }, &mut || { b("normalize_vault_name").raw(&[b"My Vault"], &[]); });
    t.row("siteLabels", &mut || { black_box(site_labels("accounts.shop.example.co.uk".into())); }, &mut || { b("site_labels").raw(&[b"accounts.shop.example.co.uk"], &[]); });
    let megabyte: Vec<u8> = (0..1 << 20).map(|i: u32| (i.wrapping_mul(2654435761) >> 24) as u8).collect();
    t.row("sealFile, 1 MB", &mut || { black_box(seal_file(megabyte.clone()).unwrap()); }, &mut || { b("seal_file").with(&[&megabyte], &[], megabyte.len()); });
    let sealed = seal_file(megabyte.clone()).unwrap();
    let file = || FileRef { label: String::new(), name: "a".into(), mime: String::new(), size: megabyte.len() as u64, blob: sealed.blob_id.clone(), key: sealed.key.clone(), folder: String::new() };
    let ff = F::default().file(&file()).0;
    t.row("openFile, 1 MB", &mut || { black_box(open_file(file(), sealed.blob.clone()).unwrap()); }, &mut || { b("open_file").with(&[&ff, &sealed.blob], &[], sealed.blob.len()); });
    let csv = format!("name,url,username,password\n{}", (0..1000).map(|i| format!("Site {i},https://www.site{i}.com/login,user{i},pass-{i}-word\n")).collect::<String>());
    t.row("planPasswordImport, 1,000 rows", &mut || { black_box(plan_password_import(Wiped(csv.clone().into_bytes()), Wiped(vec![]), 5).unwrap()); },
        &mut || end(b("plan_password_import").number(&[csv.as_bytes(), &[0; 4]], &[5])));

    // A setup, and the vault made and opened.
    t.row("a device's part of a setup: new, dealing, 3 shares", &mut || { let s = SetupSession::new(1, b"speed".to_vec()).unwrap(); s.dealing().unwrap(); for i in 1..4 { black_box(s.share_for(i).unwrap()); } },
        &mut || { let s = b("setup_session_new").number(&[b"speed"], &[1]); b("setup_session_dealing").raw(&[], &[s]); for i in 1..4 { b("setup_session_share_for").raw(&[], &[s, i]); } end(s); });
    let ids = [1u8, 2, 3];
    let hs: Vec<u64> = ids.iter().map(|i| b("setup_session_new").number(&[b"speed"], &[*i as u64])).collect();
    let dealt: Vec<Vec<u8>> = hs.iter().map(|h| b("setup_session_dealing").bytes(&[], &[*h])).collect();
    let mine: BTreeMap<u8, Vec<u8>> = hs.iter().zip(ids).map(|(h, i)| (i, b("setup_session_share_for").bytes(&[], &[*h, 1]))).collect();
    let mine_frame = mine.iter().fold(F::default().u32(3), |f, (d, s)| f.u8(*d).b(s)).0;
    let rs: Vec<_> = ids.iter().map(|i| SetupSession::new(*i, b"speed".to_vec()).unwrap()).collect();
    let rd: Vec<_> = rs.iter().map(|s| s.dealing().unwrap()).collect();
    let rm: HashMap<u8, Vec<u8>> = rs.iter().zip(ids).map(|(s, i)| (i, s.share_for(1).unwrap())).collect();
    let df = list(&dealt);
    t.row("SetupSession.finalize", &mut || { black_box(rs[0].finalize(rd.clone(), rm.clone()).unwrap()); }, &mut || end(b("setup_session_finalize").number(&[&df, &mine_frame], &[hs[0]])));
    let own = b("setup_session_finalize").number(&[&df, &mine_frame], &[hs[0]]);
    let rk = vault(0);
    let made = create_vault_unlocked(&rk[0]).unwrap();
    t.row("createVaultUnlocked", &mut || { black_box(create_vault_unlocked(&rk[0]).unwrap()); },
        &mut || { let n = b("create_vault_unlocked").ok(&[], &[own]); for i in 0..2 { end(u64::from_le_bytes(n[8 * i..8 * i + 8].try_into().unwrap())); } });
    let blobs: Vec<Vec<u8>> = rk.iter().map(|k| k.to_bytes().unwrap()).collect();
    t.row("KeyShare.fromBytes", &mut || { black_box(KeyShare::from_bytes(blobs[0].clone()).unwrap()); }, &mut || end(b("key_share_from_bytes").number(&[&blobs[0]], &[])));
    let k: Vec<u64> = blobs.iter().map(|x| b("key_share_from_bytes").number(&[x], &[])).collect();
    let vb = made.vault.to_bytes().unwrap();
    t.row("Vault.fromBytes", &mut || { black_box(Vault::from_bytes(vb.clone()).unwrap()); }, &mut || end(b("vault_from_bytes").number(&[&vb], &[])));
    let v = b("vault_from_bytes").number(&[&vb], &[]);
    let ask = made.vault.unlock_challenge().unwrap();
    t.row("KeyShare.partialUnlock", &mut || { black_box(rk[1].partial_unlock(ask.clone()).unwrap()); }, &mut || { b("key_share_partial_unlock").raw(&[&ask], &[k[1]]); });
    let parts: Vec<Vec<u8>> = (0..2).map(|i| rk[i].partial_unlock(ask.clone()).unwrap()).collect();
    let (public, pf) = (rk[0].public_shares().unwrap(), list(&parts));
    t.row("Vault.unlock", &mut || { black_box(made.vault.unlock(public.clone(), parts.clone()).unwrap()); }, &mut || end(b("vault_unlock").number(&[&public, &pf], &[v])));
    let one = { let mut e = entries::entry(&mut r); e.notes = "a note of some length ".repeat(8); e };
    let of = F::default().entry(&one).0;
    t.row("Vault.sealEntry", &mut || { black_box(made.vault.seal_entry(one.clone()).unwrap()); }, &mut || { b("vault_seal_entry").raw(&[&of], &[v]); });

    // The vault's log, the list and the locked store.
    const NOW: u64 = 1_800_000_000;
    for n in [1_000u64, 10_000] {
        // A part of a name that ends in "1000 logins" is that size alone; one without "logins" may be of no row here.
        if t.only.as_ref().is_some_and(|o| o.ends_with(" logins") && !format!(", {n} logins").ends_with(&o[o.rfind(' ').map_or(0, |e| o[..e].rfind(' ').unwrap_or(0))..])) { continue; }
        // All for Get, as an app saves a login: without it the locked store has next to nothing in it.
        let all: Vec<Entry> = list_cases::large(n).into_iter().map(|e| Entry { quick: true, ..e }).collect();
        let rl = VaultLog::new();
        for e in &all { rl.add(made.vault.seal_entry(e.clone()).unwrap()); }
        let lb = rl.to_bytes().unwrap();
        let bl = b("vault_log_from_bytes").number(&[&lb], &[]);
        t.row(&format!("Vault.unlock and the first reconcile, {n} logins"), &mut || { let u = made.vault.unlock(public.clone(), parts.clone()).unwrap(); black_box(u.reconcile(&made.vault, &rl, NOW).unwrap()); },
            &mut || { let u = b("vault_unlock").number(&[&public, &pf], &[v]); b("unlocked_vault_reconcile").raw(&[], &[u, v, bl, NOW]); end(u); });
        let (ru, bu) = (made.vault.unlock(public.clone(), parts.clone()).unwrap(), b("vault_unlock").number(&[&public, &pf], &[v]));
        t.row(&format!("reconcile again, nothing new, {n} logins"), &mut || { black_box(ru.reconcile(&made.vault, &rl, NOW).unwrap()); }, &mut || { b("unlocked_vault_reconcile").raw(&[], &[bu, v, bl, NOW]); });
        t.after(&format!("lock: the end of a session that has read {n} logins"), || { let u = made.vault.unlock(public.clone(), parts.clone()).unwrap(); u.reconcile(&made.vault, &rl, NOW).unwrap(); u }, drop,
            || { let u = b("vault_unlock").number(&[&public, &pf], &[v]); b("unlocked_vault_reconcile").raw(&[], &[u, v, bl, NOW]); u }, end);
        t.row(&format!("VaultLog.fromBytes, {n} logins"), &mut || { black_box(VaultLog::from_bytes(lb.clone()).unwrap()); }, &mut || end(b("vault_log_from_bytes").number(&[&lb], &[])));
        t.row(&format!("VaultLog.toBytes, {n} logins"), &mut || { black_box(rl.to_bytes().unwrap()); }, &mut || { b("vault_log_to_bytes").raw(&[], &[bl]); });
        t.row(&format!("VaultLog.summary, {n} logins"), &mut || { black_box(rl.summary().unwrap()); }, &mut || { b("vault_log_summary").raw(&[], &[bl]); });
        t.row(&format!("VaultLog.sketch, {n} logins"), &mut || { black_box(rl.sketch()); }, &mut || { b("vault_log_sketch").raw(&[], &[bl]); });
        t.row(&format!("VaultLog.fingerprint, {n} logins"), &mut || { black_box(rl.fingerprint()); }, &mut || { b("vault_log_fingerprint").raw(&[], &[bl]); });
        let none = VaultLog::new().summary().unwrap();
        t.row(&format!("VaultLog.deltaPartsFor a new device, {n} logins"), &mut || { black_box(rl.delta_parts_for(none.clone(), 900_000).unwrap()); }, &mut || { b("vault_log_delta_parts_for").raw(&[&none], &[bl, 900_000]); });
        let delta = rl.delta_for(none.clone()).unwrap();
        t.row(&format!("VaultLog.apply to an empty log, {n} logins"), &mut || { let l = VaultLog::new(); black_box(l.apply(&made.vault, delta.clone()).unwrap()); },
            &mut || { let l = b("vault_log_new").number(&[], &[]); b("vault_log_apply").raw(&[&delta], &[l, v]); end(l); });
        // One save, as VaultOps.save and VaultStore.save do it: the entry sealed and put in the log, the vault reconciled, the
        // slot on the disk opened (whether it has a newer share), the log to bytes for the slot and once more for its copy,
        // the slot sealed; then the list. Without the disk, base64 and the slot's JSON, which are the app's on both sides.
        let key = vulti_core::quick::SoftwareDeviceKey::from_bytes([9; 32]).unwrap();
        let mut asked = Known::default();
        let of = answers(&key, &b("vault_slot_derive_begin").ok(&[b"main"], &[]), &mut asked);
        let (rs, bs) = (VaultSlot::derive(Arc::new(asked), "main".into()).unwrap(), b("vault_slot_derive_finish").number(&[b"main", &of], &[]));
        let slot: Vec<u8> = (0..lb.len() / 3 * 4 + 4096).map(|i| b"QUJDREVGR0hJSktMTU5PUFFSU1RVVldYWVo"[i % 35]).collect();
        let blob = rs.seal(slot.clone()).unwrap();
        println!("<!-- {n} logins: the log is {} bytes, the slot's JSON {} -->", lb.len(), slot.len());
        let turn = std::cell::Cell::new(0u64);
        // The next change: another login each time, later than all there is.
        let next = || { let k = turn.get(); turn.set(k + 1); Entry { password: format!("changed {k}"), totp: None, updated_at: NOW - 1_000_000 + k, ..all[(k * 7919 % n) as usize].clone() } };
        let seal_blood = |e: &Entry| b("unlocked_vault_seal_entry").bytes(&[&F::default().entry(e).0], &[bu, v]);
        let list_of = |n: usize| { #[allow(static_mut_refs)] let o = unsafe { &OUT[n - 8..n] }; u64::from_le_bytes(o.try_into().unwrap()) };
        t.after(&format!("one save: UnlockedVault.sealEntry, {n} logins"), &next, |e| { black_box(ru.seal_entry(&made.vault, e).unwrap()); }, || F::default().entry(&next()).0, |f| { b("unlocked_vault_seal_entry").raw(&[&f], &[bu, v]); });
        t.after(&format!("one save: reconcile with one login changed, {n} logins"), || rl.add(ru.seal_entry(&made.vault, next()).unwrap()), |_| { black_box(ru.reconcile(&made.vault, &rl, NOW).unwrap()); },
            || { let s = seal_blood(&next()); b("vault_log_add").raw(&[&s], &[bl]); }, |_| { b("unlocked_vault_reconcile").raw(&[], &[bu, v, bl, NOW]); });
        t.row(&format!("one save: VaultSlot.open, {n} logins"), &mut || { black_box(rs.open(blob.clone()).unwrap()); }, &mut || { b("vault_slot_open").with(&[&blob], &[bs], blob.len()); });
        t.row(&format!("one save: VaultSlot.seal, {n} logins"), &mut || { black_box(rs.seal(slot.clone()).unwrap()); }, &mut || { b("vault_slot_seal").with(&[&slot], &[bs], slot.len()); });
        t.after(&format!("one save: entryIndex of the new list, {n} logins"), || { rl.add(ru.seal_entry(&made.vault, next()).unwrap()); ru.reconcile(&made.vault, &rl, NOW).unwrap().list }, |l| { black_box(entry_index(l, HashMap::new()).unwrap()); },
            || { let s = seal_blood(&next()); b("vault_log_add").raw(&[&s], &[bl]); list_of(b("unlocked_vault_reconcile").raw(&[], &[bu, v, bl, NOW])) }, |l| end(b("entry_index").number(&[&[0; 4]], &[l])));
        t.after(&format!("one save, all of it, {n} logins"), &next, |e| {
            rl.add(ru.seal_entry(&made.vault, e).unwrap());
            let c = ru.reconcile(&made.vault, &rl, NOW).unwrap();
            black_box(rs.open(blob.clone()).unwrap()); black_box(rl.to_bytes().unwrap()); black_box(rs.seal(slot.clone()).unwrap()); black_box(rl.to_bytes().unwrap());
            black_box(entry_index(c.list, HashMap::new()).unwrap());
        }, || F::default().entry(&next()).0, |f| {
            let s = b("unlocked_vault_seal_entry").bytes(&[&f], &[bu, v]);
            b("vault_log_add").raw(&[&s], &[bl]);
            let l = list_of(b("unlocked_vault_reconcile").raw(&[], &[bu, v, bl, NOW]));
            b("vault_slot_open").with(&[&blob], &[bs], blob.len()); b("vault_log_to_bytes").raw(&[], &[bl]); b("vault_slot_seal").with(&[&slot], &[bs], slot.len()); b("vault_log_to_bytes").raw(&[], &[bl]);
            end(b("entry_index").number(&[&[0; 4]], &[l]));
        });
        end(bs);
        end(bu); end(bl);

        let frame = F::default().entries(&all).0;
        t.row(&format!("EntryIndex.init, {n} logins"), &mut || { black_box(EntryIndex::new(Wiped(all.clone()), HashMap::new())); }, &mut || end(b("entry_index_new").number(&[&frame, &[0; 4]], &[])));
        let (ri, bi) = (EntryIndex::new(Wiped(all.clone()), HashMap::new()), b("entry_index_new").number(&[&frame, &[0; 4]], &[]));
        for (what, query, sort) in [("by name", "", IndexSort::Name), ("by date", "", IndexSort::Newest), ("a search", "bank1", IndexSort::Name)] {
            let ask = || IndexAsk { query: query.into(), sort, kind: IndexKind::All, factor: None, pill: None, used: HashMap::new() };
            let af = list_cases::ask_frame(&ask());
            t.row(&format!("EntryIndex.view, {what}, {n} logins"), &mut || { black_box(ri.view(ask(), None)); }, &mut || { b("entry_index_view").raw(&[&af], &[bi, 0]); });
        }
        for word in ["a", "mail", "amber"] {
            let ask = |q: &str| IndexAsk { query: q.into(), sort: IndexSort::Name, kind: IndexKind::All, factor: None, pill: None, used: HashMap::new() };
            let (other, af) = (list_cases::ask_frame(&ask("zq")), list_cases::ask_frame(&ask(word)));
            t.after(&format!("EntryIndex.view, \"{word}\" typed, {n} logins"), || { ri.view(ask("zq"), None); }, |_| { black_box(ri.view(ask(word), None)); },
                || { b("entry_index_view").raw(&[&other], &[bi, 0]); }, |_| { b("entry_index_view").raw(&[&af], &[bi, 0]); });
        }
        t.after(&format!("lock: the end of an EntryIndex, {n} logins"), || EntryIndex::new(Wiped(all.clone()), HashMap::new()), drop, || b("entry_index_new").number(&[&frame, &[0; 4]], &[]), end);
        let plain = list_cases::ask_frame(&IndexAsk { query: String::new(), sort: IndexSort::Name, kind: IndexKind::All, factor: None, pill: None, used: HashMap::new() });
        let letter: Vec<&Entry> = all.iter().filter(|e| e.host.starts_with('m')).collect();
        t.row(&format!("open one letter: a view and siteLabels of its {} rows, {n} logins", letter.len()), &mut || {
            black_box(ri.view(IndexAsk { query: String::new(), sort: IndexSort::Name, kind: IndexKind::All, factor: None, pill: None, used: HashMap::new() }, None));
            for e in &letter { black_box(site_labels(e.host.clone())); }
        }, &mut || { b("entry_index_view").raw(&[&plain], &[bi, 0]); for e in &letter { b("site_labels").raw(&[e.host.as_bytes()], &[]); } });
        end(bi);

        let key = vulti_core::quick::SoftwareDeviceKey::from_bytes([7; 32]).unwrap();
        let mut known = Known::default();
        let begin = |m: u64| b("quick_store_rebuild_with_begin").number(&[&frame], &[m, 20]);
        let w = b("quick_store_rebuild_begin").number(&[&frame], &[20]);
        let sites = answers(&key, &b("quick_rebuild_points").ok(&[], &[w]), &mut known);
        end(w);
        let host = all[3].host.clone();
        let one = answers(&key, &b("quick_store_get_begin").ok(&[host.as_bytes()], &[]), &mut known);
        let word = answers(&key, &b("quick_store_find_begin").ok(&[b"bank"], &[]), &mut known);
        let known = Arc::new(known);
        t.row(&format!("QuickStore.rebuildWith, no memo yet, {n} logins"), &mut || { black_box(QuickStore::rebuild_with(known.clone(), QuickKeyMemo::new(), all.clone(), 20).unwrap()); },
            &mut || { let m = b("quick_key_memo_new").number(&[], &[]); let w = begin(m); b("quick_rebuild_points").raw(&[], &[w]); end(b("quick_rebuild_finish").number(&[&sites], &[w])); end(w); end(m); });
        let (rm, bm) = (QuickKeyMemo::new(), b("quick_key_memo_new").number(&[], &[]));
        let rq = QuickStore::rebuild_with(known.clone(), rm.clone(), all.clone(), 20).unwrap();
        let w = begin(bm); let bq = b("quick_rebuild_finish").number(&[&sites], &[w]); end(w);
        t.row(&format!("QuickStore.rebuildWith, a memo of all, {n} logins"), &mut || { black_box(QuickStore::rebuild_with(known.clone(), rm.clone(), all.clone(), 20).unwrap()); },
            &mut || { let w = begin(bm); b("quick_rebuild_points").raw(&[], &[w]); end(b("quick_rebuild_finish").number(&[&[0; 5]], &[w])); end(w); });
        t.row(&format!("QuickStore.get, {n} logins"), &mut || { black_box(rq.get(known.clone(), host.clone()).unwrap()); }, &mut || { b("quick_store_get_begin").raw(&[host.as_bytes()], &[]); b("quick_store_get_finish").raw(&[host.as_bytes(), &one], &[bq]); });
        t.row(&format!("QuickStore.find, {n} logins"), &mut || { black_box(rq.find(known.clone(), "bank".into()).unwrap()); }, &mut || { b("quick_store_find_begin").raw(&[b"bank"], &[]); b("quick_store_find_finish").raw(&[b"bank", &word], &[bq]); });
        t.row(&format!("QuickStore.toBytes, {n} logins"), &mut || { black_box(rq.to_bytes().unwrap()); }, &mut || { b("quick_store_to_bytes").raw(&[], &[bq]); });
        t.after(&format!("lock: QuickKeyMemo.clear, {n} logins"), || { let m = QuickKeyMemo::new(); QuickStore::rebuild_with(known.clone(), m.clone(), all.clone(), 20).unwrap(); m }, |m| m.clear(),
            || { let m = b("quick_key_memo_new").number(&[], &[]); let w = begin(m); end(b("quick_rebuild_finish").number(&[&sites], &[w])); end(w); m }, |m| { b("quick_key_memo_clear").raw(&[], &[m]); });
        end(bq); end(bm);
    }

    if t.only.as_ref().is_some_and(|o| o.ends_with(" logins")) { return; }

    // Two devices.
    let (me, you) = (Arc::new(Me(vulti_core::pairing::SoftwareIdentity::generate(&mut vulti_core::rng::OsRng))), Arc::new(Me(vulti_core::pairing::SoftwareIdentity::generate(&mut vulti_core::rng::OsRng))));
    let handshake = || {
        let i = SessionInitiator::new(SessionPurpose::Unlock, me.clone()).unwrap();
        let w = SessionResponder::new(i.qr(), you.clone(), None).unwrap();
        let f = i.finish(w.response(), None).unwrap();
        (f.session, w.complete(f.finish_message).unwrap())
    };
    let blood = || {
        let string = |n: usize| { #[allow(static_mut_refs)] unsafe { OUT[4..n].to_vec() } };
        let i = b("session_initiator_new").number(&[&[2], &me.public_key().unwrap()], &[]);
        let qr = string(b("session_initiator_qr").raw(&[], &[i]));
        let s = b("session_responder_new_begin").number(&[&qr, &[0]], &[]);
        let m = b("session_responder_new_sign").bytes(&[&you.public_key().unwrap(), &you.seed()], &[s]);
        let w = b("session_responder_new_end").number(&[&you.sign(m).unwrap()], &[s]);
        let response = string(b("session_responder_response").raw(&[], &[w]));
        let g = b("session_initiator_finish_begin").number(&[&response, &[0]], &[i]);
        let m = b("session_initiator_finish_sign").bytes(&[&me.seed()], &[g]);
        let f = b("session_initiator_finish_end").ok(&[&me.sign(m).unwrap()], &[g]);
        let z = b("session_responder_complete").number(&[&f[12..]], &[w]);
        for h in [i, s, w, g] { end(h); }
        (u64::from_le_bytes(f[..8].try_into().unwrap()), z)
    };
    t.row("a session of two devices, both sides", &mut || { black_box(handshake()); }, &mut || { let (a, z) = blood(); end(a); end(z); });
    let ((ra, rz), (ba, bz)) = (handshake(), blood());
    let part = &megabyte[..900_000];
    t.row("SecureSession.seal and open, 900 KB", &mut || { black_box(rz.open(ra.seal(part.to_vec()).unwrap()).unwrap()); }, &mut || { let s = b("secure_session_seal").bytes(&[part], &[ba]); b("secure_session_open").raw(&[&s], &[bz]); });

    // SSH by two devices, and emergency keys.
    let key = rk[0].ssh_new_key().unwrap();
    let body = { // An SSH sign-in, as an agent is asked to sign it.
        let s = |b: &[u8]| -> Vec<u8> { [&(b.len() as u32).to_be_bytes()[..], b].concat() };
        [s(&[7; 32]), vec![50], s(b"git"), s(b"ssh-connection"), s(b"publickey"), vec![1], s(b"ssh-ed25519"), s(&key.public_key)].concat()
    };
    t.row("an SSH signature by two devices: sign, cosign, finish", &mut || {
        let s = rk[0].ssh_sign(key.key_id.clone()).unwrap();
        let c = rk[1].ssh_cosign(key.key_id.clone(), body.clone(), 1, s.commitment()).unwrap();
        black_box(s.finish(body.clone(), 2, c).unwrap());
    }, &mut || {
        let s = b("key_share_ssh_sign").number(&[&key.key_id], &[k[0]]);
        let n = b("ssh_sign_session_commitment").raw(&[], &[s]);
        #[allow(static_mut_refs)]
        let commitment = unsafe { OUT[4..n].to_vec() };
        let c = b("key_share_ssh_cosign").bytes(&[&key.key_id, &body, &commitment], &[k[1], 1]);
        b("ssh_sign_session_finish").raw(&[&body, &c], &[s, 2]);
        end(s);
    });
    let ek = vault(2);
    let four = b("key_share_from_bytes").number(&[&ek[1].to_bytes().unwrap()], &[]);
    t.row("sealEmergencyKey", &mut || { black_box(seal_emergency_key(&ek[1], "nine lives of a cat".into(), "main".into()).unwrap()); }, &mut || { b("seal_emergency_key").raw(&[b"nine lives of a cat", b"main"], &[four]); });
    let picture = emergency_gallery_picture(1, 1024, 1024);
    t.row("emergencyGalleryPicture, 1024 x 1024", &mut || { black_box(emergency_gallery_picture(1, 1024, 1024)); }, &mut || { b("emergency_gallery_picture").raw(&[], &[1, 1024, 1024]); });
    let (rp, bp) = (HiddenPicture::from_bytes(vec![7; 16]).unwrap(), b("hidden_picture_from_bytes").number(&[&[7; 16]], &[]));
    t.row("HiddenPicture.hide, 1024 x 1024", &mut || { black_box(rp.hide(picture.clone(), 1024, 1024).unwrap()); }, &mut || { b("hidden_picture_hide").raw(&[&picture], &[bp, 1024, 1024]); });
    let m = rp.hide(picture.clone(), 1024, 1024).unwrap();
    t.row("EmergencyKey.fromPicture", &mut || { black_box(EmergencyKey::from_picture(m.rgba.clone(), m.width, m.height).unwrap()); }, &mut || end(b("emergency_key_from_picture").number(&[&m.rgba], &[m.width as u64, m.height as u64])));

    eprintln!("over 1: {:?}", t.over);
}

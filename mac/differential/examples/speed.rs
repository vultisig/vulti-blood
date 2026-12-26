//! What the app's calls cost: the Blood library's exports beside vulti-ffi's functions, on the same made-up input.
//!
//!     mac/differential/speed.sh <folder of blood-ffi/build.sh -o> [part of a name]
//!
//! Blood: from frames that are ready to the frame of the answer. Rust: from owned arguments to the owned answer, WITHOUT
//! what UniFFI adds on both sides of it in the app, so the comparison favours the Rust. Each side in turns, 21 rounds of a
//! few milliseconds or more (5 when one is slow); the median of each. Prints a table.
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
use common::{Rng, F};

extern "C" {
    fn blood_op(name: *const std::ffi::c_char) -> i32;
    fn blood_call(op: i32, a: *const *const u8, n: *const usize, x: *const u64, out: *mut u8, cap: usize) -> i32;
    fn vulti_blood_thread_enter() -> i32;
}

const ROOM: usize = 1 << 26;
static mut OUT: Vec<u8> = Vec::new();
#[derive(Clone, Copy)]
struct B(i32);
fn b(name: &str) -> B { let n = std::ffi::CString::new(name).unwrap(); let op = unsafe { blood_op(n.as_ptr()) }; assert!(op >= 0, "no {name}"); B(op) }
impl B {
    fn raw(self, s: &[&[u8]], x: &[u64]) -> usize {
        let (a, n): (Vec<_>, Vec<_>) = s.iter().map(|s| (s.as_ptr(), s.len())).unzip();
        #[allow(static_mut_refs)]
        let got = unsafe { blood_call(self.0, a.as_ptr(), n.as_ptr(), x.as_ptr(), OUT.as_mut_ptr(), ROOM) };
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

fn main() {
    #[allow(static_mut_refs)]
    unsafe { assert!(vulti_blood_thread_enter() >= 0); OUT = vec![0; ROOM]; }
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
    t.row("loginsCsv, 1,000 logins", &mut || { black_box(logins_csv(all.clone())); }, &mut || { b("logins_csv").raw(&[&whole], &[]); });

    // Sites and files.
    t.row("siteLabels", &mut || { black_box(site_labels("accounts.shop.example.co.uk".into())); }, &mut || { b("site_labels").raw(&[b"accounts.shop.example.co.uk"], &[]); });
    let megabyte: Vec<u8> = (0..1 << 20).map(|i: u32| (i.wrapping_mul(2654435761) >> 24) as u8).collect();
    t.row("sealFile, 1 MB", &mut || { black_box(seal_file(megabyte.clone()).unwrap()); }, &mut || { b("seal_file").raw(&[&megabyte], &[]); });
    let sealed = seal_file(megabyte.clone()).unwrap();
    let file = || FileRef { label: String::new(), name: "a".into(), mime: String::new(), size: megabyte.len() as u64, blob: sealed.blob_id.clone(), key: sealed.key.clone(), folder: String::new() };
    let ff = F::default().file(&file()).0;
    t.row("openFile, 1 MB", &mut || { black_box(open_file(file(), sealed.blob.clone()).unwrap()); }, &mut || { b("open_file").raw(&[&ff, &sealed.blob], &[]); });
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

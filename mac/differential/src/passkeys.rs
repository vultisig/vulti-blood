//! Passkeys: made, answered with, folded and listed.

use crate::common::*;
use crate::entries::{entry, some_text};
use crate::slice::{when, HOSTS};
use crate::slots::fresh;
use vulti_ffi::*;

const SITES: [&str; 12] = ["example.com", "Login.Example.COM", " example.com ", "example.com..", "example.com .", "10.0.0.1 .", "a.okta.com", "okta.com", "localhost", "127.1", "0x7f.1", "bank.co.uk"];
const NAMES: [&str; 7] = ["ann@bank.com", "ANN@bank.com", "Ann@Bank.com", "", "bob", "É", "é"];

fn site(r: &mut Rng) -> String { if r.chance(3) { r.pick(&HOSTS).into() } else { r.pick(&SITES).into() } }
fn bytes(r: &mut Rng, n: u64) -> Vec<u8> { (0..n).map(|_| r.next() as u8).collect() }

fn register(p: &Passkey, h: &[u8]) {
    case("passkey_register", &[&F::default().passkey(p).0, h], &[], or_error(passkey_register(p.clone(), h.to_vec()), |f, r| {
        f.b(&r.credential_id).b(&r.attestation_object).b(&r.authenticator_data).b(&r.public_key_cose).b(&r.public_key_spki)
    }));
}
fn assert(p: &Passkey, h: &[u8]) {
    case("passkey_assert", &[&F::default().passkey(p).0, h], &[], or_error(passkey_assert(p.clone(), h.to_vec()), |f, a| {
        f.b(&a.credential_id).b(&a.user_handle).b(&a.authenticator_data).b(&a.signature)
    }));
}

fn lists(all: &[Entry]) {
    let frame = F::default().entries(all).0;
    let folds = passkey_folds(all.to_vec());
    case("passkey_folds", &[&frame], &[], Some(folds.iter().fold(F::default().u32(folds.len() as u32), |f, x| f.s(&x.passkey).s(&x.login)).0));
    let ids = passkey_identities(all.to_vec());
    case("passkey_identities", &[&frame], &[], Some(ids.iter().fold(F::default().u32(ids.len() as u32), |f, i| f.s(&i.rp_id).b(&i.credential_id).b(&i.user_handle).s(&i.user_name)).0));
}

pub fn passkey(r: &mut Rng) -> Passkey {
    fresh();
    let p = passkey_create(r.pick(&["example.com", "a.okta.com", "bank.co.uk", "login.example.com"]).into(), bytes(r, 8), r.pick(&NAMES).into(), some_text(r), when(r)).unwrap();
    fresh();
    p
}

pub fn cases(r: &mut Rng, scale: u64) {
    for n in 0..1_500 * scale {
        let (rp, name, shown, now) = (site(r), some_text(r), some_text(r), when(r));
        let long = match r.below(8) { 0 => *r.pick_of(&[0, 1, 64, 65, 200]), _ => 1 + r.below(64) };
        let handle = bytes(r, long);
        fresh();
        // Keys that are refused, and the last that is not.
        if r.chance(12) {
            let order = b"\xff\xff\xff\xff\x00\x00\x00\x00\xff\xff\xff\xff\xff\xff\xff\xff\xbc\xe6\xfa\xad\xa7\x17\x9e\x84\xf3\xb9\xca\xc2\xfc\x63\x25\x51".to_vec();
            let mut below = order.clone(); below[31] -= 1;
            FORCED.lock().unwrap().extend([Some(vec![0; 32]), Some(order), Some(below)]);
        }
        let got = passkey_create(rp.clone(), handle.clone(), name.clone(), shown.clone(), now);
        FORCED.lock().unwrap().clear();
        let p = got.as_ref().ok().cloned();
        case("passkey_create", &[rp.as_bytes(), &handle, name.as_bytes(), shown.as_bytes()], &[now], or_error(got, |f, p| f.passkey(p)));
        let Some(p) = p else { continue };
        let hash = bytes(r, 32);
        register(&p, &hash);
        assert(&p, &hash);
        if n % 3 > 0 { continue }
        // What a vault may hold that this version did not make.
        let mut q = p.clone();
        match r.below(8) {
            0 => q.private_key = { let n = *r.pick_of(&[0, 1, 23, 24, 31, 33, 64]); bytes(r, n) },
            1 => q.private_key = vec![0; 32],
            2 => q.private_key = vec![255; 32],
            3 => q.credential_id = { let n = *r.pick_of(&[0, 1, 23, 24, 255, 256, 1023, 1024, 70_000]); bytes(r, n) },
            4 => q.user_handle = { let n = r.below(100); bytes(r, n) },
            5 => q.rp_id = some_text(r),
            _ => {}
        }
        let h = if r.chance(3) { let n = *r.pick_of(&[0, 31, 33, 64]); bytes(r, n) } else { hash };
        register(&q, &h);
        assert(&q, &h);
    }
    for n in 0..1_200 * scale {
        let most = if n % 40 == 0 { 300 } else { 14 };
        let all: Vec<Entry> = (0..r.below(most)).map(|i| {
            let mut e = entry(r);
            if r.chance(5) { return e }
            e.id = format!("e{}", if r.chance(9) { 3 } else { i });
            e.username = r.pick(&NAMES).into();
            e.host = if r.chance(3) { site(r) } else { r.pick(&["example.com", "www.example.com", "login.example.com", "EXAMPLE.com..", "a.okta.com", "okta.com"]).into() };
            (e.item, e.file, e.deleted, e.retired_at) = (None, None, false, if r.chance(15) { 5 } else { 0 });
            (e.owner_code, e.created_at) = (r.chance(20), r.below(4));
            if r.chance(2) {
                let mut p = Passkey { rp_id: e.host.clone(), credential_id: bytes(r, 2), user_handle: bytes(r, 3), user_name: e.username.clone(), user_display_name: String::new(), private_key: bytes(r, 32), created_at: 1 };
                if r.chance(4) { p.credential_id = vec![7]; }
                (e.passkey, e.password) = (Some(p), if r.chance(9) { "both".into() } else { String::new() });
                if !r.chance(5) { e.totp = None; }
            } else { e.passkey = None; if e.password.is_empty() { e.password = "x".into(); } }
            e
        }).collect();
        lists(&all);
    }
    let whole = F::default().passkey(&passkey(r)).0;
    for bad in [&b""[..], b"\x01", &whole[..whole.len() - 1], &[&whole[..], b"\0"].concat()] {
        case("passkey_register", &[bad, &[1; 32]], &[], None);
        case("passkey_assert", &[bad, &[1; 32]], &[], None);
        case("passkey_folds", &[bad], &[], None);
        case("passkey_identities", &[bad], &[], None);
    }
    for i in [0, 2, 3] { let mut a = [&b"example.com"[..], b"h", b"n", b"d"]; a[i] = b"\xff"; case("passkey_create", &a, &[1], None); }
}

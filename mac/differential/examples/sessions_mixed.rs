//! Vaults whose members are part Rust, part Blood, each side with random bytes
//! of its own: every mix of the two in a setup, then in a reshare, must give one vault
//! key, one `k` and one signing root, and any two members open the vault.
//!
//!     cargo rustc --release --locked --example sessions_mixed -- -L <folder of libvulti_blood.a> -l static=vulti_blood
//!
//! Prints counts. All keys are made here.

use std::collections::{BTreeMap, HashMap};
use std::sync::Arc;
use vulti_ffi::*;

extern "C" {
    fn vulti_blood_thread_enter() -> i32;
    fn vb_mac_object_end(h: u64, out: *mut u8, cap: usize) -> i32;
    fn vb_mac_setup_session_new(id: u64, c: *const u8, n: usize, out: *mut u8, cap: usize) -> i32;
    fn vb_mac_setup_session_two_devices(id: u64, c: *const u8, n: usize, out: *mut u8, cap: usize) -> i32;
    fn vb_mac_setup_session_one_device(id: u64, c: *const u8, n: usize, out: *mut u8, cap: usize) -> i32;
    fn vb_mac_setup_session_dealing(h: u64, out: *mut u8, cap: usize) -> i32;
    fn vb_mac_setup_session_share_for(h: u64, to: u64, out: *mut u8, cap: usize) -> i32;
    fn vb_mac_setup_session_finalize(h: u64, d: *const u8, dn: usize, s: *const u8, sn: usize, out: *mut u8, cap: usize) -> i32;
    fn vb_mac_reshare_session_new(h: u64, p: *const u8, n: usize, out: *mut u8, cap: usize) -> i32;
    fn vb_mac_reshare_session_dealing(h: u64, out: *mut u8, cap: usize) -> i32;
    fn vb_mac_reshare_session_share_for(h: u64, to: u64, out: *mut u8, cap: usize) -> i32;
    fn vb_mac_reshare_finalize(id: u64, o: *const u8, on: usize, p: *const u8, pn: usize, d: *const u8, dn: usize, s: *const u8, sn: usize, out: *mut u8, cap: usize) -> i32;
    fn vb_mac_new_keys_finalize(id: u64, o: *const u8, on: usize, p: *const u8, pn: usize, d: *const u8, dn: usize, s: *const u8, sn: usize, out: *mut u8, cap: usize) -> i32;
    fn vb_mac_add_device_finalize(id: u64, o: *const u8, on: usize, p: *const u8, pn: usize, d: *const u8, dn: usize, s: *const u8, sn: usize, out: *mut u8, cap: usize) -> i32;
    fn vb_mac_emergency_finalize(id: u64, o: *const u8, on: usize, p: *const u8, pn: usize, d: *const u8, dn: usize, s: *const u8, sn: usize, out: *mut u8, cap: usize) -> i32;
    fn vb_mac_key_share_from_bytes(b: *const u8, n: usize, out: *mut u8, cap: usize) -> i32;
    fn vb_mac_key_share_to_bytes(h: u64, out: *mut u8, cap: usize) -> i32;
    fn vb_mac_key_share_partial_unlock(h: u64, c: *const u8, n: usize, out: *mut u8, cap: usize) -> i32;
}

const ROOM: usize = 1 << 16;
fn call(f: impl Fn(*mut u8, usize) -> i32) -> Vec<u8> {
    let mut out = vec![0u8; ROOM];
    let n = f(out.as_mut_ptr(), ROOM);
    assert!(n > 0 && out[0] == 0, "refused: {n}");
    out.truncate(n as usize);
    out
}
fn number(f: impl Fn(*mut u8, usize) -> i32) -> u64 { u64::from_le_bytes(call(f)[1..9].try_into().unwrap()) }
fn bytes(f: impl Fn(*mut u8, usize) -> i32) -> Vec<u8> { call(f)[5..].to_vec() }
fn end(h: u64) { let mut o = [0u8]; assert_eq!(unsafe { vb_mac_object_end(h, o.as_mut_ptr(), 1) }, 1); }
fn list(all: &[Vec<u8>]) -> Vec<u8> { let mut f = (all.len() as u32).to_le_bytes().to_vec(); for b in all { f.extend((b.len() as u32).to_le_bytes()); f.extend(b); } f }
fn map(all: &BTreeMap<u8, Vec<u8>>) -> Vec<u8> { let mut f = (all.len() as u32).to_le_bytes().to_vec(); for (d, b) in all { f.push(*d); f.extend((b.len() as u32).to_le_bytes()); f.extend(b); } f }

enum Session { Rust(Arc<SetupSession>), Blood(u64) }
enum Dealer { Rust(Arc<ReshareSession>), Blood(u64) }

/// `mix`: a bit for each member that Blood plays. The shares as their blobs; and device 1's, when it is the Rust's.
fn setup(kind: usize, mix: usize) -> (Vec<(u8, Vec<u8>)>, Option<Arc<KeyShare>>) {
    let ids = [[1u8, 2, 3], [1, 2, 4], [1, 4, 5]][kind];
    let c = b"mixed".to_vec();
    let all: Vec<_> = ids.iter().enumerate().map(|(i, id)| if mix >> i & 1 == 1 {
        let f = [vb_mac_setup_session_new, vb_mac_setup_session_two_devices, vb_mac_setup_session_one_device][kind];
        Session::Blood(number(|o, n| unsafe { f(*id as u64, c.as_ptr(), c.len(), o, n) }))
    } else {
        Session::Rust([SetupSession::new, SetupSession::two_devices, SetupSession::one_device][kind](*id, c.clone()).unwrap())
    }).collect();
    let dealings: Vec<_> = all.iter().map(|s| match s { Session::Rust(s) => s.dealing().unwrap(), Session::Blood(h) => bytes(|o, n| unsafe { vb_mac_setup_session_dealing(*h, o, n) }) }).collect();
    let mut first = None;
    let shares = ids.iter().zip(&all).map(|(me, s)| {
        let mine: BTreeMap<u8, Vec<u8>> = ids.iter().zip(&all).map(|(from, d)| (*from, match d {
            Session::Rust(d) => d.share_for(*me).unwrap(),
            Session::Blood(h) => bytes(|o, n| unsafe { vb_mac_setup_session_share_for(*h, *me as u64, o, n) }),
        })).collect();
        (*me, match s {
            Session::Rust(s) => {
                let k = s.finalize(dealings.clone(), mine.into_iter().collect::<HashMap<_, _>>()).unwrap();
                let b = k.to_bytes().unwrap();
                if *me == 1 { first = Some(k); }
                b
            }
            Session::Blood(h) => { let (d, m) = (list(&dealings), map(&mine)); blob(number(|o, n| unsafe { vb_mac_setup_session_finalize(*h, d.as_ptr(), d.len(), m.as_ptr(), m.len(), o, n) })) }
        })
    }).collect();
    for s in all { if let Session::Blood(h) = s { end(h) } }
    (shares, first)
}
/// What Blood writes of its share, which is ended.
fn blob(h: u64) -> Vec<u8> { let b = bytes(|o, n| unsafe { vb_mac_key_share_to_bytes(h, o, n) }); end(h); b }
fn held(b: &[u8]) -> u64 { number(|o, n| unsafe { vb_mac_key_share_from_bytes(b.as_ptr(), b.len(), o, n) }) }

fn reshare(which: usize, all: &[(u8, Vec<u8>)], who: [usize; 2], mix: usize) -> Vec<(u8, Vec<u8>)> {
    let p = [all[who[0]].0, all[who[1]].0];
    let to = match which { 0 => vec![1, 2, 3], 1 => vec![1, 4, 5], 2 => vec![1, 2, 4], _ => emergency_members(p.to_vec()) };
    let dealers: Vec<_> = who.iter().enumerate().map(|(i, w)| if mix >> i & 1 == 1 {
        let k = held(&all[*w].1);
        let s = number(|o, n| unsafe { vb_mac_reshare_session_new(k, p.as_ptr(), 2, o, n) });
        end(k);
        Dealer::Blood(s)
    } else { Dealer::Rust(ReshareSession::new(&KeyShare::from_bytes(all[*w].1.clone()).unwrap(), p.to_vec()).unwrap()) }).collect();
    let dealings: Vec<_> = dealers.iter().map(|s| match s { Dealer::Rust(s) => s.dealing().unwrap(), Dealer::Blood(h) => bytes(|o, n| unsafe { vb_mac_reshare_session_dealing(*h, o, n) }) }).collect();
    let old = KeyShare::from_bytes(all[who[0]].1.clone()).unwrap().public_shares().unwrap();
    let new = to.iter().enumerate().map(|(i, me)| {
        let mine: BTreeMap<u8, Vec<u8>> = p.iter().zip(&dealers).map(|(from, d)| (*from, match d {
            Dealer::Rust(d) => d.share_for(*me).unwrap(),
            Dealer::Blood(h) => bytes(|o, n| unsafe { vb_mac_reshare_session_share_for(*h, *me as u64, o, n) }),
        })).collect();
        (*me, if mix >> (2 + i) & 1 == 1 {
            let f = [vb_mac_reshare_finalize, vb_mac_new_keys_finalize, vb_mac_add_device_finalize, vb_mac_emergency_finalize][which];
            let (d, m) = (list(&dealings), map(&mine));
            blob(number(|o, n| unsafe { f(*me as u64, old.as_ptr(), old.len(), p.as_ptr(), 2, d.as_ptr(), d.len(), m.as_ptr(), m.len(), o, n) }))
        } else {
            let f = [reshare_finalize, new_keys_finalize, add_device_finalize, emergency_finalize][which];
            f(*me, old.clone(), p.to_vec(), dealings.clone(), mine.into_iter().collect()).unwrap().to_bytes().unwrap()
        })
    }).collect();
    for s in dealers { if let Dealer::Blood(h) = s { end(h) } }
    new
}

/// One vault key and one root for all; and every two of them open `vault`, or, without one, have the same `k`.
/// Each two: Blood's part and the Rust's, both ways.
fn whole(all: &[(u8, Vec<u8>)], vault: Option<&Vault>, key: &mut Option<Vec<u8>>, k: &mut Option<p256k::K>, count: &mut [usize; 2]) {
    let read: Vec<_> = all.iter().map(|(_, b)| KeyShare::from_bytes(b.clone()).unwrap()).collect();
    for s in &read {
        assert!(s.vault_public_key() == *key.get_or_insert_with(|| s.vault_public_key()), "another vault key");
        assert!(s.public_shares().unwrap() == read[0].public_shares().unwrap(), "other public shares");
        assert!(s.has_signing_root());
        count[0] += 1;
    }
    for i in 0..all.len() { for j in 0..all.len() {
        if i == j { continue }
        if let Some(v) = vault {
            let c = v.unlock_challenge().unwrap();
            let h = held(&all[i].1);
            let mine = bytes(|o, n| unsafe { vb_mac_key_share_partial_unlock(h, c.as_ptr(), c.len(), o, n) });
            end(h);
            v.unlock(read[i].public_shares().unwrap(), vec![mine, read[j].partial_unlock(c).unwrap()]).unwrap();
        } else {
            let got = p256k::joined(&all[i], &all[j]);
            assert!(got == *k.get_or_insert(got), "another k");
        }
        count[1] += 1;
    } }
}

/// `k` of two shares: the line through them at 0, mod P-256's order. Apart from both sides' code.
mod p256k {
    pub type K = [u32; 9];
    const N: K = [0xFC632551, 0xF3B9CAC2, 0xA7179E84, 0xBCE6FAAD, 0xFFFFFFFF, 0xFFFFFFFF, 0, 0xFFFFFFFF, 0];
    fn less(a: &K, b: &K) -> bool { a.iter().rev().lt(b.iter().rev()) }
    fn plus(a: &K, b: &K) -> K { let (mut r, mut c) = ([0; 9], 0u64); for i in 0..9 { c += a[i] as u64 + b[i] as u64; r[i] = c as u32; c >>= 32; } r }
    fn minus(a: &K, b: &K) -> K { let (mut r, mut c) = ([0; 9], 0i64); for i in 0..9 { c += a[i] as i64 - b[i] as i64; r[i] = c as u32; c >>= 32; } r }
    fn add(a: &K, b: &K) -> K { let r = plus(a, b); if less(&r, &N) { r } else { minus(&r, &N) } }
    fn times(a: &K, n: u8) -> K { (0..n).fold([0; 9], |r, _| add(&r, a)) }
    /// The number that `d` times is `a`.
    fn over(a: &K, d: u8) -> K {
        let mut a = *a;
        loop {
            let (mut r, mut q) = (0u64, [0; 9]);
            for i in (0..9).rev() { r = r << 32 | a[i] as u64; q[i] = (r / d as u64) as u32; r %= d as u64; }
            if r == 0 { return q }
            a = plus(&a, &N);
        }
    }
    fn pq(b: &[u8]) -> K {
        let t = std::str::from_utf8(b).unwrap();
        let h = &t[t.find("\"pq\":\"").unwrap() + 6..][..64];
        let mut k = [0; 9];
        for i in 0..8 { k[7 - i] = u32::from_str_radix(&h[8 * i..8 * i + 8], 16).unwrap(); }
        k
    }
    pub fn joined(a: &(u8, Vec<u8>), b: &(u8, Vec<u8>)) -> K {
        let (a, b) = if a.0 < b.0 { (a, b) } else { (b, a) };
        over(&add(&times(&pq(&a.1), b.0), &minus(&N, &times(&pq(&b.1), a.0))), b.0 - a.0)
    }
}

fn main() {
    assert!(unsafe { vulti_blood_thread_enter() } >= 0);
    let (mut setups, mut reshares, mut count) = (0, 0, [0; 2]);
    for turn in 0..4 { for kind in 0..3 { for mix in 0..8 {
        let (mut all, first) = setup(kind, mix);
        setups += 1;
        // Only the Rust can make the vault yet, when it dealt `k`.
        let vault = first.map(|k| create_vault_unlocked(&k).unwrap().vault);
        let (mut key, mut k) = (None, None);
        whole(&all, vault.as_deref(), &mut key, &mut k, &mut count);
        for step in 0..3 {
            let n = mix + 8 * turn + 5 * step + kind;
            let which = match (kind, step) { (0, 0) => 0, (1, 0) => 2, (2, 0) => 1, _ => n % 4 };
            all = reshare(which, &all, [[0, 1], [0, 2], [2, 0], [1, 2]][n % 4], (n * 7 + turn) % 64);
            reshares += 1;
            whole(&all, vault.as_deref(), &mut key, &mut k, &mut count);
        }
    } } }
    println!("{setups} setups and {reshares} reshares of Rust and Blood members: {} shares of one key each, {} pairs opened the vault or gave one k; 0 wrong", count[0], count[1]);
}

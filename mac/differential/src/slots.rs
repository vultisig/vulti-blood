//! `VaultSlot`, vault names, and the device's key as the quick store asks it too.
//!
//! The key is vulti-core's software one. It keeps what it is asked, and answers as a script says:
//! an answer of another length, or a refusal. vulti-ffi is called with it; Blood is given what an
//! app has after it asked the points of `_begin` one after the other and stopped at a refusal.

use crate::common::*;
use crate::entries::{some_text, TEXTS};
use crate::slice::{HOSTS, PIECES};
use chacha20poly1305::{aead::{Aead, KeyInit, Payload}, XChaCha20Poly1305, XNonce};
use hmac::{Hmac, KeyInit as _, Mac};
use std::sync::{Arc, Mutex};
use vulti_core::quick::{DeviceKey, SoftwareDeviceKey};
use vulti_ffi::*;

#[derive(Clone)]
pub enum Act { Yes, Long(usize), No(String) }

pub struct Dev { key: SoftwareDeviceKey, script: Vec<Act>, asked: Mutex<Vec<Vec<u8>>> }

impl DeviceKeyProvider for Dev {
    fn ecdh(&self, peer: Vec<u8>) -> Result<Vec<u8>, VultiError> {
        let mut asked = self.asked.lock().unwrap();
        let act = self.script.get(asked.len()).cloned().unwrap_or(Act::Yes);
        asked.push(peer.clone());
        self.act(&act, &peer).map_err(|reason| VultiError::DeviceKey { reason })
    }
}

impl Dev {
    pub fn new(key: [u8; 32], script: &[Act]) -> Arc<Dev> {
        Arc::new(Dev { key: SoftwareDeviceKey::from_bytes(key).unwrap(), script: script.to_vec(), asked: Mutex::default() })
    }
    fn act(&self, act: &Act, peer: &[u8]) -> Result<Vec<u8>, String> {
        let z = self.key.ecdh(&vulti_core::PublicKey::from_sec1_bytes(peer).unwrap()).unwrap().to_vec();
        match act { Act::Yes => Ok(z), Act::Long(n) => Ok(z.iter().chain(&z).chain(&z).take(*n).copied().collect()), Act::No(why) => Err(why.clone()) }
    }
    pub fn asked(&self) -> Vec<Vec<u8>> { self.asked.lock().unwrap().clone() }
    /// `KeyAnswers` of an app that asks for `points`.
    pub fn answers(&self, points: &[Vec<u8>]) -> Vec<u8> {
        let (mut all, mut no) = (vec![], None);
        for (i, p) in points.iter().enumerate() {
            match self.act(self.script.get(i).unwrap_or(&Act::Yes), p) { Ok(z) => all.push(z), Err(why) => { no = Some(why); break } }
        }
        F::default().bytes(&all).some(&no, |f, s| f.s(s)).0
    }
}

impl F {
    pub fn bytes(mut self, all: &[Vec<u8>]) -> F { self = self.u32(all.len() as u32); for b in all { self = self.b(b); } self }
}

pub fn points(all: &[Vec<u8>]) -> Answer { Some(F::default().u8(0).bytes(all).0) }

pub fn device(r: &mut Rng) -> [u8; 32] { let mut k = [0; 32]; k.iter_mut().for_each(|b| *b = r.next() as u8); k[0] &= 0x7f; k[31] |= 1; k }

/// Mostly a key that answers.
pub fn script(r: &mut Rng, of: u64) -> Vec<Act> {
    if r.chance(2) { return vec![] }
    let at = r.below(of.max(1));
    let act = match r.below(4) { 0 => Act::Long(*r.pick_of(&[0, 1, 31, 33, 64, 96])), 1 => Act::No(some_text(r)), _ => Act::No("Cancelled".into()) };
    (0..at).map(|_| Act::Yes).chain([act]).collect()
}

pub fn fresh() { GIVEN.lock().unwrap().1.clear(); }

/// What no frame of `KeyAnswers` is, and one that says nothing.
pub fn bad_answers() -> Vec<Vec<u8>> {
    let z = vec![vec![7u8; 32]];
    let good = F::default().bytes(&z).u8(0).0;
    vec![vec![], vec![1, 0, 0, 0], vec![255; 9], good[..good.len() - 1].to_vec(), [&good[..], &[0]].concat(), F::default().bytes(&z).u8(2).0,
        F::default().bytes(&[]).u8(1).b(&[0xff]).0, F::default().bytes(&[]).u8(0).0]
}

pub fn hkdf(z: &[u8], info: &[u8]) -> [u8; 32] {
    let mac = |k: &[u8], d: &[&[u8]]| -> [u8; 32] { let mut m = Hmac::<sha2::Sha256>::new_from_slice(k).unwrap(); d.iter().for_each(|d| m.update(d)); m.finalize().into_bytes().into() };
    mac(&mac(&[0; 32], &[z]), &[info, &[1]])
}

/// Text vault names are made of.
fn name(r: &mut Rng) -> String {
    match r.below(8) {
        0 => r.pick(&HOSTS).into(),
        1 => (0..r.below(70)).map(|_| *r.pick_of(&['a', 'É', 'İ', 'Σ', ' ', 'ß', '🔑', '\u{a0}', 'σ', '.'])).collect(),
        2 => { let c = *r.pick_of(&['x', 'É', '密', '🔑', 'İ']); let n = 62 + r.below(5); (0..n).map(|_| c).collect() }
        3 => format!("{}{}{}", some_text(r), char::from_u32(r.below(0x3000) as u32).unwrap_or('x'), some_text(r)),
        4 => format!(" {}\t {}\n", r.pick(&PIECES), r.pick(&PIECES)),
        _ => some_text(r),
    }
}

fn blob(got: &Result<Vec<u8>, VultiError>) -> Answer {
    or_error(match got { Ok(b) => Ok(b.clone()), Err(VultiError::Malformed { reason }) => Err(VultiError::Malformed { reason: reason.clone() }), Err(VultiError::Other { reason }) => Err(VultiError::Other { reason: reason.clone() }), _ => panic!() }, |f, b: &Vec<u8>| f.b(b))
}

fn open(at: u8, s: &VaultSlot, b: &[u8]) { case("vault_slot_open", &[b], &[object(at)], blob(&s.open(b.to_vec()))); }
fn seal(at: u8, s: &VaultSlot, p: &[u8]) -> Vec<u8> {
    fresh();
    let got = s.seal(p.to_vec());
    case("vault_slot_seal", &[p], &[object(at)], blob(&got));
    let b = got.unwrap();
    open(at, s, &b);
    b
}

fn base64(b: &[u8]) -> Vec<u8> {
    let of = b"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    b.chunks(3).flat_map(|c| {
        let n = (c[0] as u32) << 16 | (*c.get(1).unwrap_or(&0) as u32) << 8 | *c.get(2).unwrap_or(&0) as u32;
        (0..4).map(move |i| if i > c.len() { b'=' } else { of[(n >> (18 - 6 * i) & 63) as usize] })
    }).collect()
}
/// The library's own call: what the Rust seals of the three put together.
fn seal_log(at: u8, s: &VaultSlot, before: &[u8], log: &[u8], after: &[u8]) {
    fresh();
    let got = s.seal([before, &base64(log), after].concat());
    case("vault_slot_seal_log", &[before, log, after], &[object(at)], blob(&got));
    open(at, s, &got.unwrap());
}
/// Logs of every length to 200, and about the ends of a bucket, with something about them or nothing.
fn seal_logs(r: &mut Rng, at: u8, s: &VaultSlot) {
    let some = |r: &mut Rng, n: usize| -> Vec<u8> { (0..n).map(|_| r.next() as u8).collect() };
    for n in (0..200).chain(3050..3080).chain([100_000, 100_001, 100_002]) {
        let log = some(r, n);
        let (b, a) = (r.below(40) as usize, r.below(40) as usize);
        let (b, a) = match n % 4 { 0 => (0, a), 1 => (b, 0), _ => (b, a) };
        let (b, a) = (some(r, b), some(r, a));
        seal_log(at, s, &b, &log, &a);
    }
    for n in 4080..4100 { let b = some(r, n); seal_log(at, s, &b, &[], &[]); let a = some(r, n - 5); seal_log(at, s, &[1], &[2, 3], &a); }
}

/// The slot of a name, or the decoy's, in place `at`; the key's answer.
fn slot(at: u8, key: [u8; 32], of: Option<&str>, script: &[Act]) -> Option<(Arc<VaultSlot>, Vec<u8>)> {
    let make = |d: Arc<Dev>| match of { Some(n) => VaultSlot::derive(d, n.into()), None => VaultSlot::decoy(d) };
    let all = Dev::new(key, &[]);
    let begun = make(all.clone());
    let begin = match begun { Ok(_) => points(&all.asked()), Err(e) => { assert!(all.asked().is_empty()); or_error(Err::<(), _>(e), |f, _| f) } };
    match of { Some(n) => case("vault_slot_derive_begin", &[n.as_bytes()], &[], begin), None => case("vault_slot_decoy_begin", &[], &[], begin) }
    let d = Dev::new(key, script);
    let got = make(d.clone());
    let a = d.answers(&all.asked());
    let z = if script.is_empty() { a.get(8..40).unwrap_or_default().to_vec() } else { vec![] };
    let (s, answer) = match got { Ok(s) => (Some(s), makes(at)), Err(e) => (None, or_error(Err::<(), _>(e), |f, _| f)) };
    match of { Some(n) => case("vault_slot_derive_finish", &[n.as_bytes(), &a], &[], answer), None => case("vault_slot_decoy_finish", &[&a], &[], answer) }
    let s = s?;
    case("vault_slot_tag", &[], &[object(at)], Some(F::default().s(&s.tag()).0));
    Some((s, z))
}

pub fn cases(r: &mut Rng, scale: u64) {
    let named = |n: &str| case("normalize_vault_name", &[n.as_bytes()], &[], or_error(normalize_vault_name(n.into()), |f, s| f.s(s)));
    for n in TEXTS.iter().chain(&HOSTS) { named(n); }
    for c in (0..0x3100u32).chain(0x1d400..0x1d420).filter_map(char::from_u32) { named(&format!("a{c}B")); if c as u32 % 7 == 0 { named(&c.to_string()); } }
    for _ in 0..6_000 * scale { let n = name(r); named(&n); }
    for of in ["normalize_vault_name", "vault_slot_derive_begin"] { case(of, &[&[0xff]], &[], None); }

    for _ in 0..400 * scale { fresh(); let d = decoy_vault_slot(); case("decoy_vault_slot", &[], &[], Some(F::default().s(&d.tag).b(&d.blob).0)); }

    for a in bad_answers() {
        case("vault_slot_decoy_finish", &[&a], &[], None);
        case("vault_slot_derive_finish", &[b"main", &a], &[], None);
    }
    case("vault_slot_derive_finish", &[&[0xff], &F::default().bytes(&[]).u8(0).0], &[], None);
    // Another vault's slot, on another device's key.
    let far = slot(9, device(r), Some("far"), &[]).unwrap().0;
    let foreign = seal(9, &far, b"another vault's state");
    for n in 0..150 * scale {
        let key = device(r);
        let typed = name(r);
        let of = if n % 8 == 0 { None } else { Some(typed.as_str()) };
        let how = script(r, 1);
        slot(1, key, of, &how).map(|_| ends(1));
        let Some((s, z)) = slot(1, key, of, &[]) else { continue };
        // Two that are one.
        let again = slot(2, key, of, &[]).unwrap().0;
        assert_eq!(again.tag(), s.tag());
        let long = match r.below(6) { 0 => *r.pick_of(&[0, 1, 4091, 4092, 4093, 8188, 8189]), 1 => r.below(100_000), _ => r.below(5_000) };
        let state: Vec<u8> = (0..long).map(|_| r.next() as u8).collect();
        let b = seal(1, &s, &state);
        open(2, &again, &b);
        open(1, &s, &foreign);
        for _ in 0..6 {
            let mut x = b.clone();
            match r.below(4) { 0 => x.truncate(r.below(80) as usize), 1 => { let n = x.len() as u64; x.truncate(r.below(n) as usize) } 2 => x.push(0), _ => { let at = r.below(x.len() as u64) as usize; x[at] ^= 1 << r.below(8); } }
            open(1, &s, &x);
        }
        // Sealed with the slot's own key, but not as `seal` does.
        let cipher = XChaCha20Poly1305::new((&hkdf(&z, b"vulti/vault-slot/key/v1")).into());
        assert_eq!(s.tag(), hkdf(&z, b"vulti/vault-slot/tag/v1").iter().map(|b| format!("{b:02x}")).collect::<String>());
        for plain in [vec![], vec![0; 3], vec![0; 4], vec![0, 0, 0, 1], vec![0, 0, 0, 2, 5, 6], vec![0, 0, 0, 3, 5, 6], vec![255, 255, 255, 255, 1], vec![0, 0, 0, 1, 9, 9, 9]] {
            let sealed = cipher.encrypt(XNonce::from_slice(&[n as u8; 24]), Payload { msg: &plain, aad: s.tag().as_bytes() }).unwrap();
            open(1, &s, &[&[n as u8; 24][..], &sealed].concat());
        }
        ends(1); ends(2);
    }
    for bad in [object(1), object(200), 0, r.next()] {
        closed("vault_slot_tag", &[], &[bad]); closed("vault_slot_seal", &[b"x"], &[bad]); closed("vault_slot_seal_log", &[b"x", b"y", b"z"], &[bad]); closed("vault_slot_open", &[&foreign], &[bad]);
    }
    seal_logs(r, 9, &far);
    ends(9);
}

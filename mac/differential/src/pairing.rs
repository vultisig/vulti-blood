//! Pairing: the QR texts, a device's identity, handshakes and their sessions, and
//! what is sealed to a device's key.
//!
//! The Rust asks the device's keys inside a call. Here keys in software answer it
//! and keep what they were asked and said: with that, one call of the Rust is the
//! library's two or three, each with what stands between two asks. What the Rust
//! draws, it draws between the seed and the signature.

use crate::common::*;
use crate::entries::{entry, item, some_text};
use hmac::{Hmac, KeyInit, Mac};
use p384::elliptic_curve::sec1::ToSec1Point;
use sha2::{Digest, Sha256};
use std::sync::{Arc, Mutex};
use vulti_core::pairing::{IdentityKey, Offer, SoftwareIdentity};
use vulti_core::quick::{DeviceKey, SoftwareDeviceKey};
use vulti_core::rng::OsRng;
use vulti_ffi::*;

type Res<T> = Result<T, VultiError>;

fn fresh() { GIVEN.lock().unwrap().1.clear(); }
fn some(r: &mut Rng, n: u64) -> Vec<u8> { (0..n).map(|_| r.next() as u8).collect() }
fn blob(v: Res<Vec<u8>>) -> Answer { or_error(v, |f, b| f.b(b)) }
fn string(v: Res<String>) -> Answer { or_error(v, |f, s| f.s(s)) }
fn no() -> VultiError { VultiError::DeviceKey { reason: "no".into() } }
fn used() -> Answer { Some(F::default().u8(3).s("this handshake step was already used").0) }
/// A case that draws nothing, though what comes after it does.
fn before(name: &str, bytes: &[&[u8]], numbers: &[u64], answer: Answer) {
    let drawn = std::mem::take(&mut GIVEN.lock().unwrap().1);
    case(name, bytes, numbers, answer);
    GIVEN.lock().unwrap().1 = drawn;
}

// ------------------------------------------------------------- a device's keys

/// A device: what it says in place of the truth, and which of its keys refuses.
struct Person { id: Arc<SoftwareIdentity>, key: Option<Vec<u8>>, seed: Option<Vec<u8>>, signature: Option<Vec<u8>>, refuses: char, asked: Mutex<Vec<(char, Vec<u8>, Vec<u8>)>> }

impl Person {
    fn new() -> Arc<Self> { Self::of(&Arc::new(SoftwareIdentity::generate(&mut OsRng))) }
    fn honest(id: &Arc<SoftwareIdentity>) -> Self { Person { id: id.clone(), key: None, seed: None, signature: None, refuses: ' ', asked: Mutex::default() } }
    fn of(id: &Arc<SoftwareIdentity>) -> Arc<Self> { Arc::new(Self::honest(id)) }
    fn key(&self) -> Vec<u8> { self.key.clone().unwrap_or_else(|| self.id.public_key().unwrap().to_sec1_point(false).as_bytes().to_vec()) }
    fn seed(&self) -> Vec<u8> { self.seed.clone().unwrap_or_else(|| self.id.pq().unwrap().seed().to_vec()) }
    fn say(&self, what: char, message: Vec<u8>, says: Vec<u8>) -> Res<Vec<u8>> {
        self.asked.lock().unwrap().push((what, message, says.clone()));
        if self.refuses == what { Err(no()) } else { Ok(says) }
    }
    /// What it was asked since, and forgets.
    fn heard(&self) -> Vec<(char, Vec<u8>, Vec<u8>)> { std::mem::take(&mut self.asked.lock().unwrap()) }
}

impl IdentityKeyProvider for Person {
    fn public_key(&self) -> Res<Vec<u8>> { self.say('k', vec![], self.key()) }
    fn pq_seed(&self) -> Res<Vec<u8>> { self.say('q', vec![], self.seed()) }
    fn sign(&self, m: Vec<u8>) -> Res<Vec<u8>> { let s = self.signature.clone().unwrap_or_else(|| self.id.sign(&m).unwrap()); self.say('s', m, s) }
}

fn own(p: &Arc<Person>) -> Option<Vec<u8>> {
    fresh();
    let got = own_identity(p.clone());
    let b = got.as_ref().ok().cloned();
    let asked = p.heard();
    if p.refuses == ' ' { case("own_identity", &[&p.key(), &p.seed()], &[], blob(got)); } else { assert!(matches!(got, Err(VultiError::DeviceKey { .. })) && asked.last().unwrap().0 == p.refuses); }
    b
}

// ----------------------------------------------------------------- handshakes

const PURPOSES: [SessionPurpose; 6] = [SessionPurpose::Pair, SessionPurpose::Unlock, SessionPurpose::Reshare, SessionPurpose::Share, SessionPurpose::Sync, SessionPurpose::Cosign];

type Peers = Option<Vec<Vec<u8>>>;
fn peers(p: &Peers) -> Vec<u8> { F::default().some(p, |f, l| l.iter().fold(f.u32(l.len() as u32), |f, b| f.b(b))).0 }

fn initiator(at: u8, purpose: usize, p: &Arc<Person>) -> Option<Arc<SessionInitiator>> {
    fresh();
    let got = SessionInitiator::new(PURPOSES[purpose], p.clone());
    p.heard();
    if p.refuses == 'k' { assert!(got.is_err()); return None; }
    case("session_initiator_new", &[&[purpose as u8 + 1], &p.key()], &[], or_error(got.as_ref().map_err(again), |f, _| f.u64(object(at))));
    let i = got.ok()?;
    case("session_initiator_qr", &[], &[object(at)], Some(F::default().s(&i.qr()).0));
    Some(i)
}

/// An error is not `Clone`.
fn again(e: &VultiError) -> VultiError {
    match e {
        VultiError::Malformed { reason } => VultiError::Malformed { reason: reason.clone() },
        VultiError::DeviceKey { reason } => VultiError::DeviceKey { reason: reason.clone() },
        VultiError::Other { reason } => VultiError::Other { reason: reason.clone() },
        VultiError::UnknownDevice => VultiError::UnknownDevice,
        VultiError::HandshakeFailed => VultiError::HandshakeFailed,
        _ => panic!("an error that pairing has not"),
    }
}
fn refusal<T>(v: &Res<T>) -> Answer { or_error(v.as_ref().map(|_| ()).map_err(again), |_, _| panic!("no refusal")) }

/// `finish` of the initiator in place `at` (`p`'s), its session into place `to`. Steps are in place 250.
fn finish(at: u8, i: &SessionInitiator, p: &Arc<Person>, response: &[u8], allowed: &Peers, to: u8) -> Option<InitiatorResult> {
    fresh();
    let got = i.finish(response.to_vec(), allowed.clone());
    let heard = p.heard();
    let args: [&[u8]; 2] = [response, &peers(allowed)];
    if heard.is_empty() { case("session_initiator_finish_begin", &args, &[object(at)], refusal(&got)); return None; }
    assert_eq!(heard[0].0, 'q');
    before("session_initiator_finish_begin", &args, &[object(at)], makes(250));
    // Not in the Rust: the end before the device has signed.
    before("session_initiator_finish_end", &[b"early"], &[object(250)], used());
    if p.refuses != 'q' {
        match heard.get(1) {
            None => case("session_initiator_finish_sign", &[&heard[0].2], &[object(250)], refusal(&got)),
            Some((what, message, signature)) => {
                assert!(*what == 's' && heard.len() == 2);
                if message.len() != 60 { panic!("another message"); }
                case("session_initiator_finish_sign", &[&heard[0].2], &[object(250)], Some(F::default().u8(0).b(message).0));
                case("session_initiator_finish_sign", &[&heard[0].2], &[object(250)], used());
                if p.refuses != 's' {
                    case("session_initiator_finish_end", &[signature], &[object(250)], or_error(got.as_ref().map_err(again), |f, g| f.u64(object(to)).b(&g.finish_message)));
                    case("session_initiator_finish_end", &[signature], &[object(250)], used());
                }
            }
        }
    }
    fresh();
    ends(250);
    case("session_initiator_finish_begin", &args, &[object(at)], used());
    if got.is_err() { return None; }
    let g = got.ok()?;
    case("secure_session_peer_identity", &[], &[object(to)], Some(F::default().b(&g.session.peer_identity()).0));
    Some(g)
}

/// `SessionResponder.init` into place `to`.
fn respond(qr: &str, p: &Arc<Person>, allowed: &Peers, to: u8) -> Option<Arc<SessionResponder>> {
    fresh();
    let got = SessionResponder::new(qr.into(), p.clone(), allowed.clone());
    let heard = p.heard();
    let args: [&[u8]; 2] = [qr.as_bytes(), &peers(allowed)];
    if heard.is_empty() { case("session_responder_new_begin", &args, &[], refusal(&got)); return None; }
    assert_eq!(heard[0].0, 'k');
    before("session_responder_new_begin", &args, &[], makes(251));
    before("session_responder_new_end", &[b"early"], &[object(251)], used());
    if p.refuses != 'k' && p.refuses != 'q' {
        let own: [&[u8]; 2] = [&heard[0].2, &p.seed()];
        match heard.iter().find(|h| h.0 == 's') {
            None => case("session_responder_new_sign", &own, &[object(251)], refusal(&got)),
            Some((_, message, signature)) => {
                case("session_responder_new_sign", &own, &[object(251)], Some(F::default().u8(0).b(message).0));
                case("session_responder_new_sign", &own, &[object(251)], used());
                if p.refuses != 's' {
                    case("session_responder_new_end", &[signature], &[object(251)], or_error(got.as_ref().map_err(again), |f, _| f.u64(object(to))));
                    case("session_responder_new_end", &[signature], &[object(251)], used());
                }
            }
        }
    }
    fresh();
    ends(251);
    let g = got.ok()?;
    case("session_responder_response", &[], &[object(to)], Some(F::default().b(&g.response()).0));
    Some(g)
}

fn complete(at: u8, w: &SessionResponder, message: &[u8], to: u8) -> Option<Arc<SecureSession>> {
    let got = w.complete(message.to_vec());
    case("session_responder_complete", &[message], &[object(at)], or_error(got.as_ref().map_err(again), |f, _| f.u64(object(to))));
    case("session_responder_complete", &[message], &[object(at)], used());
    // Its answer is still there.
    case("session_responder_response", &[], &[object(at)], Some(F::default().b(&w.response()).0));
    let s = got.ok()?;
    case("secure_session_peer_identity", &[], &[object(to)], Some(F::default().b(&s.peer_identity()).0));
    Some(s)
}

fn seal(at: u8, s: &SecureSession, plain: &[u8]) -> Vec<u8> {
    let got = s.seal(plain.to_vec());
    let b = got.as_ref().ok().cloned().unwrap();
    // Each call counts: with other bytes too.
    changes("secure_session_seal", &[plain], &[object(at)], blob(got));
    b
}
fn open(at: u8, s: &SecureSession, sealed: &[u8]) -> bool {
    let got = s.open(sealed.to_vec());
    let ok = got.is_ok();
    case("secure_session_open", &[sealed], &[object(at)], blob(got));
    ok
}

/// Two ends of one session, in places `a` and `b`: messages both ways, also lost, twice, damaged and in another order.
fn talk(r: &mut Rng, a: (u8, &SecureSession), b: (u8, &SecureSession), n: u64) {
    for i in 0..n {
        let (from, to) = if r.chance(2) { (a, b) } else { (b, a) };
        let size = if i == 0 { 0 } else { r.below(300) };
        let (one, two) = (some(r, size), some(r, 40));
        let (x, y) = (seal(from.0, from.1, &one), seal(from.0, from.1, &two));
        assert!(!open(to.0, to.1, &y));
        let mut bad = x.clone(); bad[r.below(x.len() as u64) as usize] ^= 1 << r.below(8);
        assert!(!open(to.0, to.1, &bad));
        assert!(!open(to.0, to.1, &x[..r.below(x.len() as u64) as usize]));
        assert!(!open(from.0, from.1, &x));
        assert!(open(to.0, to.1, &x));
        assert!(!open(to.0, to.1, &x));
        assert!(open(to.0, to.1, &y));
    }
}

/// A response to `qr` that is right in all, but that its ML-KEM key is none: `ek` of a real one, with a number past q.
fn forged(qr: &str, id: &SoftwareIdentity, real: &[u8], bad: bool) -> Vec<u8> {
    let o = Offer::from_qr(qr).unwrap();
    let e = p384::Scalar::from(77_777_777u64);
    let point = |p: p384::ProjectivePoint| p384::PublicKey::from_affine(p.to_affine()).unwrap().to_sec1_point(true).as_bytes().to_vec();
    let (eph, x) = (point(p384::ProjectivePoint::GENERATOR * e), point(o.ephemeral.to_projective() * e)[1..].to_vec());
    let mut ek = real[82..82 + 1184].to_vec();
    if bad { ek[0] = 0xff; ek[1] = 0xff; }
    let (me, pq) = (id.public_key().unwrap().to_sec1_point(true).as_bytes().to_vec(), id.pq().unwrap());
    let th: [u8; 32] = [b"vulti/handshake/v3", &o.to_bytes()[..], &me, &eph, &ek, &pq.public().0].iter().fold(Sha256::new(), |h, p| h.chain_update(p)).finalize().into();
    let mac = |k: &[u8], m: &[u8]| Hmac::<Sha256>::new_from_slice(k).unwrap().chain_update(m).finalize().into_bytes().to_vec();
    let tag = mac(&mac(&o.secret, &[&x[..], &th].concat()), b"vulti/hs2/confirm/r\x01");
    let signed = [b"vulti/handshake/v3/responder", &th[..]].concat();
    [me, eph, ek, pq.public().0.to_vec(), tag, pq.sign(&signed, &mut OsRng).unwrap().to_vec(), id.sign(&signed).unwrap()].concat()
}

/// A message damaged: cut, longer, a bit in one of its parts (`ends`), or a point that is none.
fn spoilt(r: &mut Rng, m: &[u8], ends: &[usize]) -> Vec<u8> {
    let mut b = m.to_vec();
    match r.below(12) {
        0 => b.truncate(r.below(b.len() as u64) as usize),
        1 => { let end = *r.pick_of(ends); b.truncate(end + r.below(2) as usize); }
        2 => b.extend(some(r, 3)),
        3 => { b.pop(); }
        4 => { let at = *r.pick_of(&ends[..ends.len() - 1]); b[at] ^= 0xff; }
        _ => { let part = r.below(ends.len() as u64) as usize; let from = if part == 0 { 0 } else { ends[part - 1] }; let to = ends[part].min(b.len()); let at = from + r.below((to - from) as u64) as usize; b[at] ^= 1 << r.below(8); }
    }
    b
}

/// The next draws, chosen: the source's own overlap, and residue_pairing.py takes this handshake for its patterns.
fn chosen(r: &mut Rng, lengths: &[u64]) { for n in lengths { let mut b = some(r, *n); b[0] &= 0x7f; FORCED.lock().unwrap().push_back(Some(b)); } }

fn one_handshake(r: &mut Rng) {
    chosen(r, &[32, 32, 32, 32]);
    let (a, b) = (Person::new(), Person::new());
    let list = Some(vec![own(&a).unwrap(), own(&b).unwrap()]);
    chosen(r, &[48, 16, 16]);
    let i = initiator(1, 0, &a).unwrap();
    chosen(r, &[48, 64, 32]);
    let w = respond(&i.qr(), &b, &list, 2).unwrap();
    chosen(r, &[32, 32]);
    let g = finish(1, &i, &a, &w.response(), &list, 3).unwrap();
    let s = complete(2, &w, &g.finish_message, 4).unwrap();
    talk(r, (3, &g.session), (4, &s), 2);
    for at in 1..5 { ends(at); }
}

fn handshakes(r: &mut Rng, scale: u64) {
    one_handshake(r);
    let all: Vec<Arc<Person>> = (0..4).map(|_| Person::new()).collect();
    let ids: Vec<Vec<u8>> = all.iter().map(|p| own(p).unwrap()).collect();
    let bad_keys: Vec<Vec<u8>> = vec![vec![], vec![0], vec![4; 65], some(r, 65), all[0].key()[..64].to_vec(), [&all[0].key()[..], &[0]].concat(), vec![2; 33], [vec![6], all[0].key()[1..].to_vec()].concat()];
    // A key may come compressed: it is given back as ever.
    let short = all[0].id.public_key().unwrap().to_sec1_point(true).as_bytes().to_vec();
    for key in bad_keys.iter().chain([&short]) { own(&Arc::new(Person { key: Some(key.clone()), ..Person::honest(&all[0].id) })); }
    for n in [0, 31, 33, 64] { own(&Arc::new(Person { seed: Some(some(r, n)), ..Person::honest(&all[0].id) })); }
    for c in ['k', 'q'] { own(&Arc::new(Person { refuses: c, ..Person::honest(&all[0].id) })); }
    for _ in 0..20 * scale { own(&Arc::new(Person { seed: Some(some(r, 32)), ..Person::honest(&all[r.below(4) as usize].id) })); }

    // No lists of pins at all, and pins that are none.
    let odd_pins: Vec<Peers> = vec![Some(vec![]), Some(vec![vec![]]), Some(vec![ids[0][..2016].to_vec()]), Some(vec![ids[1].clone(), [&ids[0][..], &[0]].concat()]),
        Some(vec![{ let mut k = ids[0].clone(); k[40] ^= 1; k }]), Some(vec![[&[2u8; 65][..], &ids[0][65..]].concat()])];
    for n in 0..36 * scale {
        let purpose = n as usize % 6;
        let (a, b) = (&all[r.below(2) as usize], &all[2 + r.below(2) as usize]);
        let (ka, kb) = (own(a).unwrap(), own(b).unwrap());
        let mut lists: Vec<Peers> = vec![None, Some(vec![ka.clone(), kb.clone()]), Some(ids.clone())];
        lists.push(Some(vec![some(r, 0), kb.clone()].into_iter().filter(|k| !k.is_empty()).chain([ka.clone()]).collect()));
        let known = r.pick_of(&lists).clone();
        let i = initiator(1, purpose, a).unwrap();
        let qr = i.qr();
        offered(&qr);
        // The link and white space around it.
        let scanned = match r.below(4) { 0 => qr_link(qr.clone()), 1 => format!(" \n{}\t", qr_link(qr.clone()).replace("https", "HTTP")), _ => qr.clone() };
        let w = respond(&scanned, b, &known, 2).unwrap();
        let answer = w.response();
        // Pins that are none leave the initiator as it was.
        for bad in &odd_pins[1..] {
            let got = i.finish(answer.clone(), bad.clone());
            assert!(a.heard().is_empty());
            case("session_initiator_finish_begin", &[&answer, &peers(bad)], &[object(1)], refusal(&got));
        }
        let g = finish(1, &i, a, &answer, &known, 3).unwrap();
        case("session_initiator_qr", &[], &[object(1)], Some(F::default().s(&i.qr()).0));
        let s = complete(2, &w, &g.finish_message, 4).unwrap();
        // The session is its own: who made it may go first.
        if r.chance(2) { ends(1); ends(2); talk(r, (3, &g.session), (4, &s), 4); } else { talk(r, (3, &g.session), (4, &s), 2); ends(1); ends(2); }
        if n == 0 { let long = some(r, 932_000); let c = seal(3, &g.session, &long); assert!(open(4, &s, &c)); talk(r, (3, &g.session), (4, &s), 60); }
        ends(3); ends(4);
        closed("secure_session_seal", &[b"x"], &[object(3)]);
    }

    // Who is not expected, what does not verify, and keys that refuse or lie.
    let ends_r = [33, 82, 1266, 3218, 3250, 6559, 6559 + 70];
    let ends_f = [1088, 3040, 3072, 6381, 6381 + 70];
    for n in 0..220 * scale {
        let (a, b, c) = (&all[0], &all[2], &all[3]);
        let mixed = [&ids[2][..65], &ids[3][65..]].concat();
        let list: Peers = match r.below(7) { 0 => None, 1 => Some(vec![]), 2 => Some(vec![ids[3].clone()]), 3 => Some(vec![mixed.clone(), ids[2].clone(), ids[0].clone()]), 4 => r.pick_of(&odd_pins).clone(), _ => Some(ids.clone()) };
        let who = |r: &mut Rng, p: &Arc<Person>| -> Arc<Person> {
            let h = Person::honest(&p.id);
            Arc::new(match r.below(9) {
                0 => Person { refuses: 'k', ..h }, 1 => Person { refuses: 'q', ..h }, 2 => Person { refuses: 's', ..h },
                3 => Person { key: Some(r.pick_of(&bad_keys).clone()), ..h }, 4 => Person { seed: Some({ let n = r.pick_of(&[0, 31, 33]); some(r, *n) }), ..h },
                5 => Person { signature: Some({ let n = r.pick_of(&[0, 1, 70, 300]); some(r, *n) }), ..h },
                // Another device's keys, which are good ones.
                6 => Person { key: Some(c.key()), ..h }, 7 => Person { seed: Some(c.seed()), ..h },
                _ => h,
            })
        };
        // The one who shows the QR lies in its key from the start, or later.
        let pa = if n % 4 == 0 { who(r, a) } else { a.clone() };
        let Some(i) = initiator(5, n as usize % 6, &pa) else { continue };
        let mut qr = i.qr();
        if n % 5 == 1 { qr = spoilt_qr(r, &qr); offered(&qr); }
        let pb = if n % 4 == 1 { who(r, b) } else { b.clone() };
        let their = if r.chance(2) { list.clone() } else { None };
        let w = respond(&qr, &pb, &their, 6);
        if let Some(w) = &w {
            let mut answer = w.response();
            if n % 4 == 2 { answer = spoilt(r, &answer, &ends_r); }
            let mine = if n % 4 == 3 && !odd_pins[1..].contains(&list) { list.clone() } else { None };
            let g = finish(5, &i, &pa, &answer, &mine, 7);
            if let Some(g) = &g {
                let mut m = g.finish_message.clone();
                if n % 4 == 3 { m = spoilt(r, &m, &ends_f); }
                if let Some(s) = complete(6, w, &m, 8) { talk(r, (7, &g.session), (8, &s), 1); ends(8); }
                ends(7);
            }
            ends(6);
        }
        ends(5);
    }

    // A message of another handshake, and a key that is none though all else is right.
    for bad in [false, true] {
        let i = initiator(5, 0, &all[0]).unwrap();
        let j = initiator(6, 0, &all[0]).unwrap();
        let w = respond(&i.qr(), &all[2], &None, 7).unwrap();
        assert!(finish(6, &j, &all[0], &w.response(), &None, 9).is_none());
        let f = forged(&i.qr(), &all[3].id, &w.response(), bad);
        let g = finish(5, &i, &all[0], &f, &None, 9);
        assert_eq!(g.is_none(), bad);
        if let Some(g) = g { assert!(complete(7, &w, &g.finish_message, 10).is_none()); ends(9); }
        for at in [5, 6, 7] { ends(at); }
    }
    // Zero drawn for an ephemeral key.
    FORCED.lock().unwrap().push_back(Some(vec![0; 48]));
    assert!(initiator(5, 1, &all[0]).is_none());
    let i = initiator(5, 1, &all[0]).unwrap();
    FORCED.lock().unwrap().push_back(Some(vec![0; 48]));
    assert!(respond(&i.qr(), &all[2], &None, 6).is_none());

    // Numbers that are of nothing, or of another kind; arguments that are none.
    let (w, none) = (respond(&i.qr(), &all[2], &None, 6).unwrap(), peers(&None));
    let g = finish(5, &i, &all[0], &w.response(), &None, 7).unwrap();
    for bad in [object(200), 0, r.next(), object(5), object(6), object(7)] {
        if bad != object(5) { closed("session_initiator_qr", &[], &[bad]); closed("session_initiator_finish_begin", &[b"x", &none], &[bad]); closed("session_initiator_finish_begin", &[b"x", &peers(&odd_pins[1])], &[bad]); }
        closed("session_initiator_finish_sign", &[&[1; 32]], &[bad]);
        closed("session_initiator_finish_end", &[&[1; 70]], &[bad]);
        closed("session_responder_new_sign", &[&all[0].key(), &[1; 32]], &[bad]);
        closed("session_responder_new_end", &[&[1; 70]], &[bad]);
        if bad != object(6) { closed("session_responder_response", &[], &[bad]); closed("session_responder_complete", &[b"x"], &[bad]); }
        if bad != object(7) { closed("secure_session_peer_identity", &[], &[bad]); closed("secure_session_seal", &[b"x"], &[bad]); closed("secure_session_open", &[&[1; 40]], &[bad]); }
    }
    for bad in [&b""[..], &[2], &[1], &[0, 0], &[1, 1, 0, 0, 0], &[1, 1, 0, 0, 0, 9, 0, 0, 0, 1], &[1, 255, 255, 255, 255]] {
        case("session_initiator_finish_begin", &[b"x", bad], &[object(5)], None);
        case("session_responder_new_begin", &[i.qr().as_bytes(), bad], &[], None);
    }
    case("session_responder_new_begin", &[b"\xff", &none], &[], None);
    for bad in [&b""[..], &[0], &[7], &[1, 1]] { case("session_initiator_new", &[bad, &all[0].key()], &[], None); }
    assert!(complete(6, &w, &g.finish_message, 8).is_some());
    for at in 5..9 { ends(at); }
}

// ------------------------------------------------------------------- QR texts

fn offered(qr: &str) {
    let got = read_offer(qr.into());
    case("read_offer", &[qr.as_bytes()], &[], or_error(got, |f, o| f.u8(PURPOSES.iter().position(|p| *p == o.purpose).unwrap() as u8 + 1).b(&o.identity).b(&o.session_id)));
}

/// A code changed where each part of it is looked at.
fn spoilt_qr(r: &mut Rng, qr: &str) -> String {
    let mut b = qr.as_bytes().to_vec();
    let hex = |b: &mut Vec<u8>, at: usize, v: &str| b[7 + 2 * at..7 + 2 * at + v.len()].copy_from_slice(v.as_bytes());
    match r.below(12) {
        0 => hex(&mut b, 0, r.pick(&["00", "01", "02", "04"])),
        1 => hex(&mut b, 1, r.pick(&["00", "07", "FF", "06", "01"])),
        2 => hex(&mut b, 18, r.pick(&["00", "01", "04", "05"])),
        3 => hex(&mut b, 51, r.pick(&["00", "01", "04", "05"])),
        4 => { let at = 19 + r.below(32) as usize; hex(&mut b, at, "A5"); }
        5 => { let at = 52 + r.below(48) as usize; hex(&mut b, at, "5A"); }
        6 => { let at = 7 + r.below(232) as usize; b[at] = *r.pick_of(b"gG/:@`x "); }
        7 => { b.pop(); if r.chance(2) { b.pop(); } }
        8 => b.extend(r.pick(&["0", "00", ".", " 0"]).bytes()),
        9 => { let at = r.below(7) as usize; b[at] ^= 0x20; }
        10 => return format!("VULTI1:{}", qr[7..].to_lowercase()),
        _ => return format!("{}{qr}", r.pick(&["x", "https://vulti.org/c", "https://vulti.org/c# ", "http://vulti.org/c#", "HTTPS://VULTI.ORG/C#", "https://vulti.org/d#", "\u{3000}"])),
    }
    String::from_utf8(b).unwrap()
}

fn split(t: &str) {
    case("split_qr", &[t.as_bytes()], &[], or_error(split_qr(t.into()), |f, s| f.s(&s.qr).s(&s.vault_name).s(&s.tailcat)));
}
fn linked(t: &str) { case("qr_link", &[t.as_bytes()], &[], Some(F::default().s(&qr_link(t.into())).0)); }

fn texts(r: &mut Rng, scale: u64) {
    let p = Person::new();
    let codes: Vec<String> = (0..6).map(|n| SessionInitiator::new(PURPOSES[n], p.clone()).ok().unwrap().qr()).collect();
    fresh();
    for c in &codes { offered(c); }
    let names = ["main", "Main", " My  Vault ", "", " ", "\t", "a\u{1}b", "ΑΣ ΣΑΣ", "İstanbul", "密码", "a.b", "\u{85}x", "\u{7f}", "main\u{a0}main", "🔑"];
    // As an iroh node is named, with its relay, and as Tailscale does.
    let routes = ["iroh:ae58ff8833241ac82d6ff7611046ed67b5072d142c588d0063e942d9a75502b6?relay=https://euw1-1.relay.iroh.network./", "nodeabq2o3hjsbdkzfdupqtbeyo5m62ygzbjbq", "mac.tail1234.ts.net:41641", "", "x", "Straße 9", "a\u{0}b"];
    for bad in [&b"\xff"[..], b"\xed\xa0\x80"] {
        for of in ["qr_link", "split_qr", "read_offer"] { case(of, &[bad], &[], None); }
        for args in [[bad, b"main"], [b"x", bad]] { case("qr_with_vault", &args, &[], None); case("qr_with_tailcat", &[args[0], args[1], b"r"], &[], None); }
        case("qr_with_tailcat", &[b"x", b"main", bad], &[], None);
    }
    // A byte that is no text where a dot would be, and names as no code of ours has them.
    for bad in [&b"x\xff6D61696E"[..], b"x.6D61696E\xffMFRGG", b"x\xff.6D61696E", b"x.6D61696E.MFRGG\xff"] { case("split_qr", &[bad], &[], None); }
    // Each place in a word and in four of them. 0xAE is a dot's byte with the top bit.
    for at in 0..41 { for odd in [0xAEu8, 0xFF] { let mut b = vec![b'A'; 41]; b[at] = odd; case("split_qr", &[&b], &[], None); b.extend(b".6D61"); case("split_qr", &[&b], &[], None); } }
    for n in 0..41 { split(&"A".repeat(n)); split(&format!("{}.6D61", "A".repeat(n))); split(&format!("{}.6D61.MFRGG", "A".repeat(n))); }
    for (n, tail) in [(63, ""), (64, ""), (65, ""), (64, ".MFRGG"), (65, ".MFRGG")] { split(&format!("VULTI1:x.{}{tail}", "61".repeat(n))); }
    for before in ["", " ", "\n", "\u{a0}", "h", "H", "https://vulti.org/c", "https://vulti.org/c#", "HTTP://vulti.org/C#", "https://vulti.org/c# ", " http://vulti.org/c#"] {
        for after in ["", ".MFRGG", " ", ".MFRGG "] { split(&format!("{before}VULTI1:00.6D61696E{after}")); }
    }
    for odd in ["7F", "617F", "6120", "2061", "612061", "61202061", "0061", "C3A9", "C389", "80", "61C2A061", "41"] { split(&format!("x.{odd}")); split(&format!(" https://vulti.org/c#x.{odd}.MFRGG\n")); }
    for n in 0..1500 * scale {
        let code = r.pick_of(&codes).clone();
        let odd = match r.below(4) { 0 => some_text(r), 1 => spoilt_qr(r, &code), 2 => format!("VULTI1:{}", some_text(r)), _ => code.clone() };
        offered(&odd); linked(&odd); linked(&code);
        let name = match r.below(5) { 0 => some_text(r), 1 => "é".repeat(60 + r.below(8) as usize), 2 => "İ".repeat(30 + r.below(5) as usize), _ => r.pick(&names).to_string() };
        let route = match r.below(5) { 0 => some_text(r), 1 => "r".repeat(596 + r.below(8) as usize), 2 => "ü".repeat(298 + r.below(5) as usize), _ => r.pick(&routes).to_string() };
        let of = if n % 5 == 0 { format!("{odd}{}", r.pick(&["", ".", "x"])) } else { code.clone() };
        let (a, b) = (qr_with_vault(of.clone(), name.clone()), qr_with_tailcat(of.clone(), name.clone(), route.clone()));
        let made = [a.as_ref().ok().cloned(), b.as_ref().ok().cloned()];
        case("qr_with_vault", &[of.as_bytes(), name.as_bytes()], &[], string(a));
        case("qr_with_tailcat", &[of.as_bytes(), name.as_bytes(), route.as_bytes()], &[], string(b));
        split(&odd);
        for t in made.into_iter().flatten() {
            split(&t); linked(&t); split(&qr_link(t.clone())); offered(&t);
            let mut parts: Vec<String> = t.split('.').map(String::from).collect();
            let at = 1 + r.below(parts.len() as u64 - 1) as usize;
            parts[at] = match r.below(9) {
                0 => String::new(), 1 => parts[at].to_lowercase(), 2 => format!("{}0", parts[at]), 3 => "4D61696E".into(), 4 => "FF".into(), 5 => "20".into(),
                6 => "A".repeat([960, 961, 962, 1, 2][r.below(5) as usize]), 7 => parts[at].chars().rev().collect(), _ => format!("{}=", parts[at]),
            };
            split(&format!("{}{}", parts.join("."), r.pick(&["", "", " ", ".", ".MFRGG", "."])));
        }
    }
}

// ------------------------------------------------ what is sealed to a device's key

struct Device { key: SoftwareDeviceKey, answer: Option<Vec<u8>>, asked: Mutex<Option<(Vec<u8>, Vec<u8>)>> }
impl DeviceKeyProvider for Device {
    fn ecdh(&self, peer: Vec<u8>) -> Res<Vec<u8>> {
        let right = self.key.ecdh(&vulti_core::PublicKey::from_sec1_bytes(&peer).unwrap()).unwrap().to_vec();
        let said = self.answer.clone().unwrap_or(right);
        *self.asked.lock().unwrap() = Some((peer, said.clone()));
        Ok(said)
    }
}

/// `call` with a key that keeps what it was asked, as `<name>_begin` and `<name>_finish`.
fn halves<T>(name: &str, key: &[u8; 32], answer: Option<Vec<u8>>, own: &[u8], sealed: &[u8], call: impl Fn(Arc<Device>) -> Res<T>, ok: impl Fn(F, &T) -> F) -> Option<T> {
    fresh();
    let d = Arc::new(Device { key: SoftwareDeviceKey::from_bytes(*key).unwrap(), answer, asked: Mutex::new(None) });
    let got = call(d.clone());
    let (begin, end) = (format!("{name}_begin"), format!("{name}_finish"));
    let said = or_error(got.as_ref().map_err(again), |f, g| ok(f, g));
    match d.asked.lock().unwrap().take() {
        Some((peer, x)) => { case(&begin, &[own, sealed], &[], Some(F::default().u8(0).b(&peer).0)); case(&end, &[own, sealed, &x], &[], said); }
        // Refused before the key is asked: by both halves.
        None => { case(&begin, &[own, sealed], &[], said.clone()); case(&end, &[own, sealed, &[1; 32]], &[], said); }
    }
    got.ok()
}

fn package(f: F, p: &DevicePackage) -> F { f.s(&p.mark).u64(p.seq).entries(&p.entries).texts(&p.recent) }
fn open_package(key: &[u8; 32], answer: Option<Vec<u8>>, own: &[u8], sealed: &[u8]) -> Option<DevicePackage> {
    halves("open_device_package", key, answer, own, sealed, |d| open_device_package(d, own.to_vec(), sealed.to_vec()), package)
}
fn note(f: F, n: &UnsyncedNote) -> F { f.s(&n.site).s(&n.username).s(&n.kind).u64(n.at).s(&n.by) }
fn open_note(key: &[u8; 32], answer: Option<Vec<u8>>, own: &[u8], sealed: &[u8]) -> Option<UnsyncedNote> {
    halves("open_unsynced_note", key, answer, own, sealed, |d| open_unsynced_note(d, own.to_vec(), sealed.to_vec()), note)
}

fn seal_package(to: &[u8], p: &DevicePackage) -> Option<Vec<u8>> {
    fresh();
    let got = seal_device_package(to.to_vec(), p.clone());
    let b = got.as_ref().ok().cloned();
    case("seal_device_package", &[to, &package(F::default(), p).0], &[], blob(got));
    b
}
fn seal_note(to: &[u8], n: &UnsyncedNote) -> Option<Vec<u8>> {
    fresh();
    let got = seal_unsynced_note(to.to_vec(), n.clone());
    let b = got.as_ref().ok().cloned();
    case("seal_unsynced_note", &[to, &note(F::default(), n).0], &[], blob(got));
    b
}

/// An entry that a package more often keeps than not.
fn kept(r: &mut Rng) -> Entry {
    let mut e = entry(r);
    if !r.chance(3) { e.deleted = false; e.retired_at = 0; e.quick = true; }
    if r.chance(3) { let mut i = item(r); i.kind = r.pick(&["card", "identity", "wifi", "note", "ssh"]).into(); i.fields.insert("number".into(), r.pick(&["4111", " ", "\u{a0}1"]).into()); i.fields.insert("ssid".into(), some_text(r)); e.item = Some(i); }
    if r.chance(5) { e.totp = None; e.owner_code = true; }
    e
}

/// JSON that a package or a note is not written as, but may be read from.
fn odd_json(r: &mut Rng, good: &str) -> String {
    let words = ["null", "true", "\"x\"", "0", "1", "2", "255", "256", "-1", "1.0", "1e0", "[]", "{}", "{\"label\":\"a\",\"name\":\"b\"}", "[\"a\",\"b\"]", "\"\\ud800\"", "\"\\u00e9\"", "18446744073709551616"];
    let mut t = good.to_string();
    match r.below(8) {
        0 => { let n = t.len() as u64; let mut at = r.below(n) as usize; while !t.is_char_boundary(at) { at -= 1; } t.truncate(at); }
        1 => t.push_str(r.pick(&[" ", "x", "{}", "\n"])),
        2 => t = t.replacen('{', r.pick(&["{\"new\":[1,{}],", "{\"v\":1,", "{\"quick\":true,", "{\"t\":\"x\","]), 1 + r.below(2) as usize),
        // The value of one of its names changed, or left out.
        _ => {
            let places: Vec<usize> = t.match_indices("\":").map(|m| m.0 + 2).collect();
            let from = *r.pick_of(&places);
            let mut v = serde_json::Deserializer::from_str(&t[from..]).into_iter::<serde_json::Value>();
            if v.next().is_some_and(|x| x.is_ok()) {
                let to = from + v.byte_offset();
                if r.chance(4) {
                    let start = t[..from - 2].rfind('"').unwrap();
                    let (start, to) = if t[to..].starts_with(',') { (start, to + 1) } else if t[..start].ends_with(',') { (start - 1, to) } else { (start, to) };
                    t.replace_range(start..to, "");
                } else { t.replace_range(from..to, r.pick(&words)); }
            }
        }
    }
    t
}

fn sealed_things(r: &mut Rng, scale: u64) {
    let keys: Vec<([u8; 32], Vec<u8>)> = (0..3).map(|_| { let k = SoftwareDeviceKey::generate(&mut OsRng); (k.to_bytes(), k.public_key().unwrap().to_sec1_point(false).as_bytes().to_vec()) }).collect();
    let short = [&[2 + (keys[0].1[64] & 1)][..], &keys[0].1[1..33]].concat();
    let bad_keys: Vec<Vec<u8>> = vec![vec![], vec![0], vec![4; 65], keys[0].1[..64].to_vec(), [&[2][..], &[255; 32]].concat()];
    let a_note = |r: &mut Rng| UnsyncedNote { site: some_text(r), username: some_text(r), kind: r.pick(&["add", "edit", "passkey", "file", "", "later"]).into(), at: r.next() >> r.below(64), by: if r.chance(2) { String::new() } else { some_text(r) } };
    let raw = |to: &[u8], plain: &[u8], aad: &[u8]| vulti_core::seal::seal(&vulti_core::PublicKey::from_sec1_bytes(to).unwrap(), plain, aad, &mut OsRng).unwrap();
    const PACKAGE: &[u8] = b"vulti/device-package/v1";
    const NOTE: &[u8] = b"vulti/share/v1";

    let few = DevicePackage { mark: "0123456789abcdef".into(), seq: 7, entries: vec![kept(r)], recent: vec![] };
    for bad in &bad_keys {
        assert!(seal_package(bad, &few).is_none());
        let n = a_note(r); assert!(seal_note(bad, &n).is_none());
        open_package(&keys[0].0, None, bad, &[2; 90]); open_note(&keys[0].0, None, bad, &[2; 90]);
    }
    for bad in [&b""[..], &[1, 0, 0, 0], &package(F::default(), &few).u8(0).0] { case("seal_device_package", &[&keys[0].1, bad], &[], None); case("seal_unsynced_note", &[&keys[0].1, bad], &[], None); }
    // Zero drawn: no point.
    FORCED.lock().unwrap().push_back(Some(vec![0; 32])); assert!(seal_package(&keys[0].1, &few).is_none());
    let n = a_note(r); FORCED.lock().unwrap().push_back(Some(vec![0; 32])); assert!(seal_note(&keys[0].1, &n).is_none());

    for n in 0..500 * scale {
        let (key, public) = r.pick_of(&keys).clone();
        let to = if key == keys[0].0 && r.chance(2) { short.clone() } else { public.clone() };
        let entries: Vec<Entry> = (0..r.below(if n % 50 == 0 { 300 } else { 9 })).map(|_| kept(r)).collect();
        let mut recent: Vec<String> = entries.iter().filter(|_| r.chance(3)).map(|e| e.id.clone()).collect();
        if r.chance(4) { recent.push(some_text(r)); }
        let p = DevicePackage { mark: if r.chance(9) { some_text(r) } else { format!("{:016x}", r.next()) }, seq: r.next() >> r.below(64), entries, recent };
        let sealed = seal_package(&to, &p).unwrap();
        assert!(open_package(&key, None, &to, &sealed).is_some());
        let one = a_note(r);
        let written = seal_note(&to, &one).unwrap();
        assert!(open_note(&key, None, &to, &written).is_some());
        // Neither opens as the other.
        assert!(open_package(&key, None, &public, &written).is_none() && open_note(&key, None, &public, &sealed).is_none());

        // The wrong key, an answer that is wrong, and what was sealed damaged.
        let other = r.pick_of(&keys).clone();
        let answer = match r.below(4) { 0 => { let n = r.pick_of(&[0, 31, 33, 65]); Some(some(r, *n)) } 1 => Some(some(r, 32)), 2 => Some(vec![255; 32]), _ => None };
        for (is, all) in [(true, &sealed), (false, &written)] {
            let mut b = all.clone();
            match r.below(5) { 0 => b.truncate(r.below(60) as usize), 1 => { let at = r.below(b.len() as u64) as usize; b[at] ^= 1 << r.below(8); } 2 => b[0] = *r.pick_of(&[0, 1, 4, 5]), 3 => { let at = 1 + r.below(32) as usize; b[at] ^= 1; } _ => {} }
            if is { open_package(&key, answer.clone(), &other.1, &b); open_package(&key, None, &public, &b); } else { open_note(&key, answer.clone(), &other.1, &b); open_note(&key, None, &public, &b); }
        }
        // Sealed as it should be, and written otherwise.
        let of = DevicePackage { entries: p.entries.iter().take(3).cloned().collect(), ..p.clone() };
        let plain = vulti_core_open(&key, &seal_device_package(public.clone(), of).unwrap(), PACKAGE);
        for _ in 0..4 { let t = odd_json(r, &plain); let s = raw(&public, t.as_bytes(), PACKAGE); open_package(&key, None, &public, &s); }
        let plain = vulti_core_open(&key, &written, NOTE);
        for _ in 0..4 { let t = odd_json(r, plain.trim_end()); let s = raw(&public, t.as_bytes(), NOTE); open_note(&key, None, &public, &s); }
    }
    let (key, public) = keys[1].clone();
    for t in [&b""[..], b"\xff", b"{\"v\":2,\"mark\":\"\",\"seq\":0,\"entries\":[]}", b"{\"v\":0,\"mark\":\"\",\"seq\":0,\"entries\":[]}", b"{\"v\":256,\"mark\":\"\",\"seq\":0,\"entries\":[]}", b"[1,\"m\",5,[[true,\"h\"],[],{\"totp\":null,\"recent\":true},[false,\"\",\"\",\"\",\"\",null,null,null,null,true]]]", b"[1,\"m\",5,[],6]", b"{\"v\":1,\"mark\":\"\",\"seq\":0,\"entries\":[[1]]}"] {
        open_package(&key, None, &public, &raw(&public, t, PACKAGE));
    }
    for t in [&b""[..], b"{}", b"[\"vulti/unsynced\",1,\"a\",\"b\",\"c\",5]", b"[\"vulti/unsynced\",1,\"a\",\"b\",\"c\",5,\"d\"]", b"[\"vulti/unsynced\",2,\"a\",\"b\",\"c\",5]", b"[\"vulti/other\",1,\"a\",\"b\",\"c\",5]"] {
        open_note(&key, None, &public, &raw(&public, t, NOTE));
    }
    // As long as a package can be, and one byte more: made of a login's notes.
    let mut e = kept(r); e.item = None; e.file = None; e.password = "p".into(); e.notes = "n".repeat(1000); e.deleted = false; e.retired_at = 0; e.quick = true;
    let mut p = DevicePackage { mark: "m".into(), seq: 1, entries: vec![e], recent: vec![] };
    let long = seal_package(&public, &p).unwrap().len() - 49;
    p.entries[0].notes = "n".repeat(1000 + 512 * 1024 - long);
    let sealed = seal_package(&public, &p).unwrap();
    assert_eq!(sealed.len(), 512 * 1024 + 49);
    assert!(open_package(&key, None, &public, &sealed).is_some());
    p.entries[0].notes.push('n');
    assert!(seal_package(&public, &p).is_none());
    assert!(open_package(&key, None, &public, &[&sealed[..], &[0]].concat()).is_none());
}

fn vulti_core_open(key: &[u8; 32], sealed: &[u8], aad: &[u8]) -> String {
    let k = SoftwareDeviceKey::from_bytes(*key).unwrap();
    let x = k.ecdh(&vulti_core::seal::ephemeral_of(sealed).unwrap()).unwrap();
    String::from_utf8(vulti_core::seal::open_with_x(&x, &k.public_key().unwrap(), sealed, aad).unwrap()).unwrap()
}

pub fn cases(r: &mut Rng, scale: u64) {
    for _ in 0..200 * scale { fresh(); let s = new_pq_identity_seed(); case("new_pq_identity_seed", &[], &[], Some(F::default().b(&s).0)); }
    texts(r, scale);
    sealed_things(r, scale);
    handshakes(r, scale);
}

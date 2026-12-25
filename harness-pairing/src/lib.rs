//! EXPERIMENT (reports/crypto/pairing.md). Two sides of the same operations:
//! [`blood`], the functions blood/pairing exports, and [`rust`], the real
//! pairing.rs of vulti-core through its public functions. [`copy`] is the
//! same file compiled into this crate with src/peek.rs added (build.rs),
//! for the state the core keeps private. [`forge`] makes messages no honest
//! device sends, right in all but one thing.
//!
//! Nothing here prints a key: a failing case is named by its seed and number,
//! which replay it.

pub const BAD_ARG: i64 = -1;
pub const TOO_SMALL: i64 = -2;
pub const BAD_POINT: i64 = -101;
pub const MALFORMED: i64 = -102;
pub const HANDSHAKE_FAILED: i64 = -103;
pub const UNKNOWN_DEVICE: i64 = -104;
pub const DECRYPT: i64 = -105;
pub const DEVICE_KEY: i64 = -106;
pub const NO_RANDOM: i64 = -107;
/// An identity that refuses answers this.
pub const REFUSED: i64 = -1077;
/// Not codes of the library: the call trapped; an error pairing.rs has not.
pub const TRAPPED: i64 = -999;
pub const OTHER: i64 = -998;

/// The bytes an operation gives, or its code.
pub type Out = Result<Vec<u8>, i64>;

pub const OFFER: usize = 116;
pub const RESPONSE_FIXED: usize = 33 + 49 + 1184;
pub const CT: usize = 1088;
pub const PQ: usize = 1952;
pub const PQ_SIG: usize = 3309;
pub const PIN: usize = 33 + PQ;
pub const SESSION: usize = 1 + 16 + PIN + 6 + 80;

// What `crate::...` is to the core's files compiled here.
pub mod error {
    pub use vulti_core::error::{Error, Result};
}
pub mod pq_identity {
    pub use vulti_core::pq_identity::*;
}
include!(concat!(env!("OUT_DIR"), "/mods.rs"));

/// A device: its keys, which of its calls fails (1 public_key, 2 pq, 3 sign)
/// and the P-256 key it claims to have, if not its own.
#[derive(Clone)]
pub struct Who {
    pub ec: [u8; 32],
    pub seed: [u8; 32],
    pub fail: u8,
    pub claim: Option<[u8; 33]>,
}

impl Who {
    pub fn new(r: &mut Rng) -> Self {
        let mut ec: [u8; 32] = r.bytes(32).try_into().unwrap();
        ec[0] &= 0x7f;
        Who { ec, seed: r.bytes(32).try_into().unwrap(), fail: 0, claim: None }
    }
    pub fn key(&self) -> p256::ecdsa::SigningKey {
        p256::ecdsa::SigningKey::from_slice(&self.ec).unwrap()
    }
    /// Its own P-256 public key.
    pub fn public(&self) -> [u8; 33] {
        self.key().verifying_key().to_sec1_point(true).as_bytes().try_into().unwrap()
    }
    /// What it shows.
    pub fn shown(&self) -> [u8; 33] {
        self.claim.unwrap_or_else(|| self.public())
    }
    pub fn pq(&self) -> vulti_core::pq_identity::PqIdentity {
        vulti_core::pq_identity::PqIdentity::from_seed(self.seed)
    }
    /// Its pin: what it shows, and its own ML-DSA key.
    pub fn pin(&self) -> Vec<u8> {
        [&self.shown()[..], &self.pq().public().0].concat()
    }
    pub fn bytes(&self) -> Vec<u8> {
        let mut b = Vec::with_capacity(99);
        b.extend_from_slice(&self.ec);
        b.extend_from_slice(&self.seed);
        b.extend_from_slice(&[self.fail, self.claim.is_some() as u8]);
        if let Some(c) = &self.claim {
            b.extend_from_slice(c);
        }
        b
    }
}

/// None; or pins one after the other.
pub fn allowed(pins: Option<&[Vec<u8>]>) -> Vec<u8> {
    match pins {
        None => vec![0],
        Some(p) => [&[1u8][..], &p.concat()].concat(),
    }
}

/// The two parts of an answer that has the length of the first in front.
pub fn two(b: &[u8]) -> (Vec<u8>, Vec<u8>) {
    let n = u32::from_le_bytes(b[..4].try_into().unwrap()) as usize;
    (b[4..4 + n].to_vec(), b[4 + n..].to_vec())
}

pub mod blood {
    use super::*;

    type P = *const u8;
    extern "C" {
        fn vpr_new(purpose: u8, w: P, wl: usize, r: P, rl: usize, o: *mut u8, ol: usize, u: *mut u8, ul: usize) -> i64;
        fn vpr_respond(f: P, fl: usize, w: P, wl: usize, a: P, al: usize, r: P, rl: usize, o: *mut u8, ol: usize, u: *mut u8, ul: usize) -> i64;
        fn vpr_finish(i: P, il: usize, w: P, wl: usize, p: P, pl: usize, a: P, al: usize, r: P, rl: usize, o: *mut u8, ol: usize, u: *mut u8, ul: usize) -> i64;
        fn vpr_complete(s: P, sl: usize, f: P, fl: usize, o: *mut u8, ol: usize) -> i64;
        fn vpr_session(s: *mut u8, sl: usize, op: i64, d: P, dl: usize, o: *mut u8, ol: usize) -> i64;
        fn vpr_offer(op: i64, a: P, al: usize, o: *mut u8, ol: usize) -> i64;
        fn vpr_roster(op: i64, r: P, rl: usize, a: P, al: usize, o: *mut u8, ol: usize) -> i64;
        fn vpr_generate(r: P, rl: usize, o: *mut u8, ol: usize, u: *mut u8, ul: usize) -> i64;
        fn vpr_identity(op: i64, w: P, wl: usize, m: P, ml: usize, o: *mut u8, ol: usize) -> i64;
        fn vpr_purpose(j: P, jl: usize, o: *mut u8, ol: usize) -> i64;
        fn vpr_load(kind: i64, s: P, sl: usize) -> i64;
        fn blood_last_trap_code() -> i32;
    }

    pub fn last_trap() -> i32 {
        unsafe { blood_last_trap_code() }
    }

    /// The room is filled with a pattern first, so bytes that were not
    /// written do not pass for an answer. Answers are their length plus one:
    /// 0 is a trap.
    fn out(cap: usize, f: impl FnOnce(*mut u8, usize) -> i64) -> Out {
        let mut o = vec![0xa5u8; cap];
        let n = f(o.as_mut_ptr(), cap);
        if last_trap() != 0 || n == 0 {
            return Err(TRAPPED);
        }
        if n < 0 {
            return Err(n);
        }
        o.truncate(n as usize - 1);
        Ok(o)
    }
    /// `Who.bytes`, wiped when done: the search for what is left of a secret
    /// (bin/secrets) must not find the harness's own.
    struct Keys(Vec<u8>);
    impl std::ops::Deref for Keys {
        type Target = [u8];
        fn deref(&self) -> &[u8] { &self.0 }
    }
    impl Drop for Keys {
        fn drop(&mut self) { self.0.iter_mut().for_each(|b| unsafe { std::ptr::write_volatile(b, 0) }) }
    }
    fn drawn(cap: usize, f: impl FnOnce(*mut u8, usize, *mut u8, usize) -> i64) -> (Out, u64) {
        let mut u = [0u8; 8];
        let r = out(cap, |o, ol| f(o, ol, u.as_mut_ptr(), 8));
        (r, u64::from_le_bytes(u))
    }

    const ROOM: usize = 12_000;

    pub fn new(purpose: u8, who: &Who, random: &[u8]) -> (Out, u64) {
        let w = Keys(who.bytes());
        drawn(ROOM, |o, ol, u, ul| unsafe { vpr_new(purpose, w.as_ptr(), w.len(), random.as_ptr(), random.len(), o, ol, u, ul) })
    }
    pub fn respond(offer: &[u8], who: &Who, allowed: &[u8], random: &[u8]) -> (Out, u64) {
        let w = Keys(who.bytes());
        drawn(ROOM, |o, ol, u, ul| unsafe {
            vpr_respond(offer.as_ptr(), offer.len(), w.as_ptr(), w.len(), allowed.as_ptr(), allowed.len(), random.as_ptr(), random.len(), o, ol, u, ul)
        })
    }
    pub fn finish(initiator: &[u8], who: &Who, response: &[u8], allowed: &[u8], random: &[u8]) -> (Out, u64) {
        let w = Keys(who.bytes());
        drawn(ROOM, |o, ol, u, ul| unsafe {
            vpr_finish(
                initiator.as_ptr(), initiator.len(), w.as_ptr(), w.len(), response.as_ptr(), response.len(), allowed.as_ptr(), allowed.len(),
                random.as_ptr(), random.len(), o, ol, u, ul,
            )
        })
    }
    pub fn complete(responder: &[u8], finish: &[u8]) -> Out {
        out(ROOM, |o, ol| unsafe { vpr_complete(responder.as_ptr(), responder.len(), finish.as_ptr(), finish.len(), o, ol) })
    }
    pub fn seal(session: &mut [u8], plain: &[u8]) -> Out {
        out(plain.len() + 64, |o, ol| unsafe { vpr_session(session.as_mut_ptr(), session.len(), 0, plain.as_ptr(), plain.len(), o, ol) })
    }
    pub fn open(session: &mut [u8], sealed: &[u8]) -> Out {
        out(sealed.len() + 64, |o, ol| unsafe { vpr_session(session.as_mut_ptr(), session.len(), 1, sealed.as_ptr(), sealed.len(), o, ol) })
    }
    pub fn offer(op: i64, a: &[u8]) -> Out {
        out(a.len() + 1024, |o, ol| unsafe { vpr_offer(op, a.as_ptr(), a.len(), o, ol) })
    }
    pub fn roster(op: i64, roster: &[u8], a: &[u8]) -> Out {
        out(roster.len() + 64, |o, ol| unsafe { vpr_roster(op, roster.as_ptr(), roster.len(), a.as_ptr(), a.len(), o, ol) })
    }
    pub fn generate(random: &[u8]) -> (Out, u64) {
        drawn(64, |o, ol, u, ul| unsafe { vpr_generate(random.as_ptr(), random.len(), o, ol, u, ul) })
    }
    pub fn identity(op: i64, who: &Who, msg: &[u8]) -> Out {
        let w = Keys(who.bytes());
        out(ROOM, |o, ol| unsafe { vpr_identity(op, w.as_ptr(), w.len(), msg.as_ptr(), msg.len(), o, ol) })
    }
    /// Only the reading of a state (1 initiator, 2 responder, 3 session).
    pub fn load(kind: i64, state: &[u8]) {
        assert_eq!(unsafe { vpr_load(kind, state.as_ptr(), state.len()) }, 1);
    }
    pub fn purpose(json: &[u8]) -> Out {
        out(64, |o, ol| unsafe { vpr_purpose(json.as_ptr(), json.len(), o, ol) })
    }
}

/// The caller's bytes as Rust's `rng`: each used once, in order. It panics
/// when they give out, so it is given enough; `at` says how many were taken.
pub struct Given<'a> {
    pub bytes: &'a [u8],
    pub at: usize,
}

impl rand_core::TryRng for Given<'_> {
    type Error = core::convert::Infallible;
    fn try_next_u32(&mut self) -> Result<u32, Self::Error> {
        let mut b = [0u8; 4];
        self.try_fill_bytes(&mut b)?;
        Ok(u32::from_le_bytes(b))
    }
    fn try_next_u64(&mut self) -> Result<u64, Self::Error> {
        let mut b = [0u8; 8];
        self.try_fill_bytes(&mut b)?;
        Ok(u64::from_le_bytes(b))
    }
    fn try_fill_bytes(&mut self, dst: &mut [u8]) -> Result<(), Self::Error> {
        let end = self.at + dst.len();
        dst.copy_from_slice(&self.bytes[self.at..end]);
        self.at = end;
        Ok(())
    }
}

impl rand_core::TryCryptoRng for Given<'_> {}

pub fn code(e: vulti_core::Error) -> i64 {
    use vulti_core::Error::*;
    match e {
        BadPoint => BAD_POINT,
        Malformed => MALFORMED,
        HandshakeFailed => HANDSHAKE_FAILED,
        UnknownDevice => UNKNOWN_DEVICE,
        Decrypt => DECRYPT,
        DeviceKey(s) if s == "refused" => REFUSED,
        DeviceKey(s) if s == "ML-DSA signing failed" => DEVICE_KEY,
        _ => OTHER,
    }
}

pub fn ec(b: &[u8]) -> p256::PublicKey {
    p256::PublicKey::from_sec1_bytes(b).expect("a key of the harness's own")
}

/// The same functions over the core ([`rust`]) and over the copy with the
/// peeking functions ([`copy`]).
macro_rules! side {
    ($name:ident, $pairing:path) => {
        pub mod $name {
            use super::*;
            use p256::ecdsa::signature::Signer;
            pub use $pairing::{Initiator, Offer, Pin, Purpose, Responder, Roster, Session, SoftwareIdentity};
            use $pairing::{self as pairing, IdentityKey};

            impl IdentityKey for Who {
                fn public_key(&self) -> vulti_core::Result<p256::PublicKey> {
                    if self.fail == 1 {
                        return Err(vulti_core::Error::DeviceKey("refused".into()));
                    }
                    Ok(ec(&self.shown()))
                }
                fn sign(&self, message: &[u8]) -> vulti_core::Result<Vec<u8>> {
                    if self.fail == 3 {
                        return Err(vulti_core::Error::DeviceKey("refused".into()));
                    }
                    let s: p256::ecdsa::Signature = self.key().sign(message);
                    Ok(s.to_der().as_bytes().to_vec())
                }
                fn pq(&self) -> vulti_core::Result<vulti_core::pq_identity::PqIdentity> {
                    if self.fail == 2 {
                        return Err(vulti_core::Error::DeviceKey("refused".into()));
                    }
                    Ok(Who::pq(self))
                }
            }

            pub const PURPOSES: [Purpose; 6] = [Purpose::Pair, Purpose::Unlock, Purpose::Reshare, Purpose::Share, Purpose::Sync, Purpose::Cosign];

            pub fn pin(b: &[u8]) -> Pin {
                Pin { ec: ec(&b[..33]), pq: vulti_core::pq_identity::PqPublic::from_bytes(&b[33..]).unwrap() }
            }
            pub fn pin_bytes(p: &Pin) -> Vec<u8> {
                use p256::elliptic_curve::sec1::ToSec1Point;
                [p.ec.to_sec1_point(true).as_bytes(), &p.pq.0].concat()
            }
            fn pins(allowed: &[u8]) -> Option<Vec<Pin>> {
                (allowed[0] == 1).then(|| allowed[1..].chunks(PIN).map(pin).collect())
            }

            pub fn new(purpose: u8, who: &Who, random: &[u8]) -> (Result<Initiator, i64>, u64) {
                let mut rng = Given { bytes: random, at: 0 };
                let r = Initiator::new(PURPOSES[purpose as usize - 1], who, &mut rng).map_err(code);
                (r, rng.at as u64)
            }
            pub fn respond(offer: &[u8], who: &Who, allowed: &[u8], random: &[u8]) -> (Result<(Vec<u8>, Responder), i64>, u64) {
                let offer = match Offer::from_bytes(offer) {
                    Ok(o) => o,
                    Err(e) => return (Err(code(e)), 0),
                };
                let mut rng = Given { bytes: random, at: 0 };
                let r = Responder::respond(&offer, who, pins(allowed).as_deref(), &mut rng).map_err(code);
                (r, rng.at as u64)
            }
            pub fn finish(i: Initiator, who: &Who, response: &[u8], allowed: &[u8], random: &[u8]) -> (Result<(Vec<u8>, Session), i64>, u64) {
                let mut rng = Given { bytes: random, at: 0 };
                let r = i.finish(who, response, pins(allowed).as_deref(), &mut rng).map_err(code);
                (r, rng.at as u64)
            }
            pub fn complete(r: Responder, finish: &[u8]) -> Result<Session, i64> {
                r.complete(finish).map_err(code)
            }
            /// What a session shows: purpose, session id, peer, code.
            pub fn shown(s: &Session) -> Vec<u8> {
                [&[s.purpose as u8][..], &s.session_id, &pin_bytes(&Pin::of(s)), s.code.as_bytes()].concat()
            }
            pub fn seal(s: &mut Session, plain: &[u8]) -> Out {
                s.seal(plain).map_err(code)
            }
            pub fn open(s: &mut Session, sealed: &[u8]) -> Out {
                s.open(sealed).map_err(code)
            }

            pub fn offer(op: i64, a: &[u8]) -> Out {
                let text = || std::str::from_utf8(a).map_err(|_| BAD_ARG);
                Ok(match op {
                    1 => Offer::from_bytes(a).map_err(code)?.to_bytes(),
                    2 => Offer::from_qr(text()?).map_err(code)?.to_bytes(),
                    3 => Offer::from_bytes(a).map_err(code)?.to_qr().into_bytes(),
                    4 => format!("{:?}", Offer::from_bytes(a).map_err(code)?).into_bytes(),
                    5 => pairing::qr_link(text()?).into_bytes(),
                    6 => pairing::unlink_qr(text()?).as_bytes().to_vec(),
                    7 => text()?.as_bytes().to_vec(),
                    _ => return Err(BAD_ARG),
                })
            }
            pub fn roster(op: i64, roster: &[u8], a: &[u8]) -> Out {
                let mut devices = std::collections::BTreeMap::new();
                for d in roster.chunks(1 + PIN) {
                    devices.insert(d[0], pin(&d[1..]));
                }
                let r = Roster { devices };
                Ok(match op {
                    1 => r.id_of(&p256::PublicKey::from_sec1_bytes(a).map_err(|_| BAD_POINT)?).into_iter().collect(),
                    2 => r.peers_of(a[0]).iter().flat_map(pin_bytes).collect(),
                    4 => vec![],
                    _ => r.fingerprint(&p384::PublicKey::from_sec1_bytes(a).map_err(|_| BAD_POINT)?).into_bytes(),
                })
            }
            /// The keys are private: what is compared is what they show.
            pub fn generate(random: &[u8]) -> (SoftwareIdentity, u64) {
                let mut rng = Given { bytes: random, at: 0 };
                let s = SoftwareIdentity::generate(&mut rng);
                (s, rng.at as u64)
            }
            pub fn identity(op: i64, who: &dyn IdentityKey, msg: &[u8]) -> Out {
                if op == 1 { Pin::from_identity(who).map(|p| pin_bytes(&p)) } else { who.sign(msg) }.map_err(code)
            }
            pub fn purpose(json: &[u8]) -> Out {
                serde_json::from_slice::<Purpose>(json).map(|p| serde_json::to_vec(&p).unwrap()).map_err(|_| MALFORMED)
            }
        }
    };
}
side!(rust, vulti_core::pairing);
side!(copy, crate::pairing_copy);

/// Messages made with the crates pairing.rs is made with, by its steps, so
/// that one thing can be wrong and everything after it right: a tag over a
/// KEM key that is none, signatures over what is shown, and so on.
pub mod forge {
    use super::*;
    use hkdf::Hkdf;
    use p256::ecdsa::signature::Signer;
    use p256::elliptic_curve::point::AffineCoordinates;
    use p256::elliptic_curve::sec1::ToSec1Point;
    use sha2::{Digest, Sha256};

    const DST: &[u8] = b"vulti/handshake/v3";

    fn sha(parts: &[&[u8]]) -> [u8; 32] {
        let mut h = Sha256::new();
        parts.iter().for_each(|p| h.update(p));
        h.finalize().into()
    }
    pub fn scalar(r: &mut Rng) -> p384::Scalar {
        use p384::elliptic_curve::ff::PrimeField;
        let mut b = r.bytes(48);
        b[0] &= 0x7f;
        p384::Scalar::from_repr(b.as_slice().try_into().unwrap()).unwrap()
    }
    pub fn public(k: &p384::Scalar) -> Vec<u8> {
        p384::PublicKey::from_affine((p384::ProjectivePoint::GENERATOR * k).to_affine()).unwrap().to_sec1_point(true).as_bytes().to_vec()
    }
    fn dh(k: &p384::Scalar, peer: &[u8]) -> Vec<u8> {
        let p = p384::PublicKey::from_sec1_bytes(peer).unwrap();
        (p.to_projective() * k).to_affine().x().to_vec()
    }
    /// n - s in place of s: the other signature that is as good.
    pub fn twin(der: &[u8]) -> Vec<u8> {
        let s = p256::ecdsa::Signature::from_der(der).unwrap();
        let (r, s) = (s.r(), s.s());
        p256::ecdsa::Signature::from_scalars(*r, -*s).unwrap().to_der().as_bytes().to_vec()
    }
    fn sign(who: &Who, role: &[u8], th: &[u8; 32], rnd: &mut Rng) -> (Vec<u8>, Vec<u8>) {
        let m = [DST, role, th].concat();
        let bytes = rnd.bytes(32);
        let pq = who.pq().sign(&m, &mut Given { bytes: &bytes, at: 0 }).unwrap();
        let s: p256::ecdsa::Signature = who.key().sign(&m);
        (pq.to_vec(), s.to_der().as_bytes().to_vec())
    }

    /// A response to `offer` from `who`, with the KEM key `ek` (or a good
    /// one of its own) and the ML-DSA key it shows.
    pub fn response(offer: &[u8], who: &Who, ek: Option<&[u8]>, pq_shown: Option<&[u8]>, r: &mut Rng) -> Vec<u8> {
        let k = scalar(r);
        let eph = public(&k);
        let own = libcrux_ml_kem::mlkem768::generate_key_pair(r.bytes(64).try_into().unwrap());
        let ek = ek.unwrap_or(own.pk()).to_vec();
        let pq = pq_shown.map_or_else(|| who.pq().public().0.to_vec(), <[u8]>::to_vec);
        let me = who.shown();
        let th1 = sha(&[DST, offer, &me, &eph, &ek, &pq]);
        let x = dh(&k, &offer[51..100]);
        let mut tag = [0u8; 32];
        Hkdf::<Sha256>::new(Some(&offer[100..]), &[&x[..], &th1].concat()).expand(b"vulti/hs2/confirm/r", &mut tag).unwrap();
        let (s1, s2) = sign(who, b"/responder", &th1, r);
        [&me[..], &eph, &ek, &pq, &tag, &s1, &s2].concat()
    }

    /// A finish to `response`, from who made `offer` with the scalar `k`.
    pub fn finish(offer: &[u8], k: &p384::Scalar, who: &Who, response: &[u8], pq_shown: Option<&[u8]>, r: &mut Rng) -> Vec<u8> {
        let (eph, ek, their_pq) = (&response[33..82], &response[82..RESPONSE_FIXED], &response[RESPONSE_FIXED..RESPONSE_FIXED + PQ]);
        let th1 = sha(&[DST, offer, &response[..33], eph, ek, their_pq]);
        let x = dh(k, eph);
        let ek: [u8; 1184] = ek.try_into().unwrap();
        let (ct, ss) = libcrux_ml_kem::mlkem768::encapsulate(&ek.into(), r.bytes(32).try_into().unwrap());
        let pq = pq_shown.map_or_else(|| who.pq().public().0.to_vec(), <[u8]>::to_vec);
        let th2 = sha(&[DST, &th1, ct.as_slice(), &pq]);
        let mut tag = [0u8; 32];
        Hkdf::<Sha256>::new(Some(&offer[100..]), &[&x[..], &ss, &th2].concat()).expand(b"vulti/hs2/confirm/i", &mut tag).unwrap();
        let (s1, s2) = sign(who, b"/initiator", &th2, r);
        [ct.as_slice(), &pq[..], &tag, &s1, &s2].concat()
    }

    /// The secrets of a handshake, for the search for what is left of them:
    /// from the initiator's scalar, the offer, the response, the finish and
    /// the KEM's seed.
    pub fn secrets(k: &p384::Scalar, offer: &[u8], response: &[u8], finish: &[u8], kem_seed: &[u8]) -> Vec<(&'static str, Vec<u8>)> {
        use libcrux_ml_kem::mlkem768::{decapsulate, generate_key_pair, MlKem768Ciphertext};
        let end = RESPONSE_FIXED + PQ;
        let th1 = sha(&[DST, offer, &response[..end]]);
        let x = dh(k, &response[33..82]);
        let ct: [u8; CT] = finish[..CT].try_into().unwrap();
        let ss = decapsulate(generate_key_pair(kem_seed.try_into().unwrap()).private_key(), &MlKem768Ciphertext::from(ct));
        let th2 = sha(&[DST, &th1, &ct, &finish[CT..CT + PQ]]);
        let (prk1, _) = Hkdf::<Sha256>::extract(Some(&offer[100..]), &[&x[..], &th1].concat());
        let (prk2, h) = Hkdf::<Sha256>::extract(Some(&offer[100..]), &[&x[..], &ss, &th2].concat());
        let key = |info: &[u8]| {
            let mut out = vec![0u8; 32];
            h.expand(info, &mut out).unwrap();
            out
        };
        vec![
            ("QR secret", offer[100..].to_vec()), ("ECDH x", x), ("KEM secret", ss.to_vec()), ("HKDF prk (tag)", prk1.to_vec()), ("HKDF prk (keys)", prk2.to_vec()),
            ("key i2r", key(b"vulti/hs2/key/i2r")), ("key r2i", key(b"vulti/hs2/key/r2i")),
        ]
    }

    /// An offer from `who` with the scalar `k`.
    pub fn offer(purpose: u8, who: &Who, k: &p384::Scalar, r: &mut Rng) -> Vec<u8> {
        [&[3, purpose][..], &r.bytes(16), &who.shown(), &public(k), &r.bytes(16)].concat()
    }
}

/// xoshiro256**, seeded by splitmix64: the cases of a run from its seed.
pub struct Rng([u64; 4]);

impl Rng {
    pub fn new(seed: u64) -> Self {
        let mut z = seed;
        let mut next = || {
            z = z.wrapping_add(0x9e37_79b9_7f4a_7c15);
            let mut x = z;
            x = (x ^ (x >> 30)).wrapping_mul(0xbf58_476d_1ce4_e5b9);
            x = (x ^ (x >> 27)).wrapping_mul(0x94d0_49bb_1331_11eb);
            x ^ (x >> 31)
        };
        Rng([next(), next(), next(), next()])
    }

    /// The generator of case `i` under `seed`: any case replays alone.
    pub fn for_case(seed: u64, i: u64) -> Self {
        Rng::new(seed ^ i.wrapping_mul(0xd6e8_feb8_6659_fd93).rotate_left(17))
    }

    pub fn u64(&mut self) -> u64 {
        let s = &mut self.0;
        let r = s[1].wrapping_mul(5).rotate_left(7).wrapping_mul(9);
        let t = s[1] << 17;
        s[2] ^= s[0];
        s[3] ^= s[1];
        s[1] ^= s[2];
        s[0] ^= s[3];
        s[2] ^= t;
        s[3] = s[3].rotate_left(45);
        r
    }

    /// 0..=max.
    pub fn upto(&mut self, max: u64) -> u64 {
        ((self.u64() as u128 * (max as u128 + 1)) >> 64) as u64
    }

    pub fn chance(&mut self, one_in: u64) -> bool {
        self.upto(one_in - 1) == 0
    }

    pub fn fill(&mut self, out: &mut [u8]) {
        for c in out.chunks_mut(8) {
            let w = self.u64().to_le_bytes();
            c.copy_from_slice(&w[..c.len()]);
        }
    }

    pub fn bytes(&mut self, n: usize) -> Vec<u8> {
        let mut v = vec![0u8; n];
        self.fill(&mut v);
        v
    }

    pub fn pick<'a, T>(&mut self, of: &'a [T]) -> &'a T {
        &of[self.upto(of.len() as u64 - 1) as usize]
    }
}

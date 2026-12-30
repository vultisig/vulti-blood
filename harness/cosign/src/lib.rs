//! EXPERIMENT (reports/crypto/cosign.md). Two sides of the same operations:
//! [`blood`], the functions blood/cosign exports, and [`rust`], the real
//! `vulti_core::cosign`, through its public functions; and the key shares they
//! need, made by the real `vulti_core::sharing`. Key shares, parts and proofs
//! cross as serde JSON. As harness/shares' src/lib.rs, which says more.
//!
//! Nothing here prints a key, a share or a nonce: a failing case is named by
//! its seed and number, which replay it.

pub const BAD_ARG: i64 = -1;
pub const TOO_SMALL: i64 = -2;
pub const BAD_DEVICE_ID: i64 = -1_000_000;
pub const BAD_SCALAR: i64 = -10_000_000;
pub const BAD_JSON: i64 = -11_000_000;
pub const NO_RANDOM: i64 = -12_000_000;
/// Not a code of the library: the call trapped.
pub const TRAPPED: i64 = -999;
/// Not a code of the library: an error of vulti-core none of these functions
/// should give.
pub const OTHER: i64 = -998;

/// The bytes an operation gives, or its code.
pub type Out = Result<Vec<u8>, i64>;

/// What `crate::error` is to group.rs.
pub mod error {
    pub use vulti_core::error::{Error, Result};
}

#[allow(dead_code)]
mod core_group {
    include!(concat!(env!("OUT_DIR"), "/group_mod.rs"));
}

/// The host's device keys, which both sides ask: Blood through the C
/// function `vco_host_ecdh` it links to, Rust through `quick::DeviceKey`.
pub mod host {
    use p256::elliptic_curve::ff::PrimeField;
    use p256::elliptic_curve::sec1::ToSec1Point;
    use p256::{PublicKey, Scalar};
    use std::sync::Mutex;

    #[derive(Clone)]
    pub enum Key {
        /// Answers with this scalar (a key in software: tests only).
        Software([u8; 32]),
        /// The user said no.
        Refusing,
        /// Answers 32 bytes that are nobody's x.
        Lying([u8; 32]),
    }

    struct Slot {
        key: Key,
        calls: u64,
    }

    static KEYS: Mutex<Vec<Slot>> = Mutex::new(Vec::new());

    /// A device key; what it gives is the `ctx` to ask it by.
    pub fn add(key: Key) -> u64 {
        let mut keys = KEYS.lock().unwrap();
        keys.push(Slot { key, calls: 0 });
        keys.len() as u64 - 1
    }

    /// Another key in its place (src/bin/secrets.rs).
    pub fn set(ctx: u64, key: Key) {
        KEYS.lock().unwrap()[ctx as usize].key = key;
    }

    /// How many times it was asked.
    pub fn calls(ctx: u64) -> u64 {
        KEYS.lock().unwrap()[ctx as usize].calls
    }

    /// As crypto-seam's `VcEcdh`: 0 and the x-coordinate, or not 0.
    pub fn ecdh(ctx: u64, peer: &[u8], x: &mut [u8]) -> i32 {
        let key = {
            let mut keys = KEYS.lock().unwrap();
            let Some(slot) = keys.get_mut(ctx as usize) else { return 2 };
            slot.calls += 1;
            slot.key.clone()
        };
        if peer.len() != 65 || peer[0] != 4 || x.len() != 32 {
            return 3;
        }
        match key {
            Key::Refusing => 1,
            Key::Lying(bytes) => {
                x.copy_from_slice(&bytes);
                0
            }
            Key::Software(secret) => {
                let Ok(peer) = PublicKey::from_sec1_bytes(peer) else { return 4 };
                let Some(s) = Option::<Scalar>::from(Scalar::from_repr(secret.into())) else { return 5 };
                let Ok(shared) = PublicKey::from_affine((peer.to_projective() * s).to_affine()) else { return 6 };
                x.copy_from_slice(&shared.to_sec1_point(true).as_bytes()[1..]);
                0
            }
        }
    }

    /// What blood/cosign's `Host.ecdh` is linked to.
    ///
    /// # Safety
    /// `peer` is `peer_len` bytes to read, `x` is `x_len` bytes to write.
    #[no_mangle]
    pub unsafe extern "C" fn vco_host_ecdh(ctx: u64, peer: *const u8, peer_len: usize, x: *mut u8, x_len: usize) -> i32 {
        ecdh(ctx, std::slice::from_raw_parts(peer, peer_len), std::slice::from_raw_parts_mut(x, x_len))
    }
}

pub mod blood {
    use super::*;

    type P = *const u8;
    extern "C" {
        fn vco_is_cosigner(id: u8) -> i64;
        fn vco_next_id(q: P, ql: usize) -> i64;
        fn vco_enroll_part(k: P, kl: usize, p: P, pl: usize, id: u8, s: P, sl: usize, o: *mut u8, ol: usize) -> i64;
        fn vco_enroll_finish(id: u8, q: P, ql: usize, p: P, pl: usize, o: *mut u8, ol: usize) -> i64;
        fn vco_public(op: i64, q: P, ql: usize, id: u8, o: *mut u8, ol: usize) -> i64;
        fn vco_seal_part(p: P, pl: usize, k: P, kl: usize, r: P, rl: usize, o: *mut u8, ol: usize, u: *mut u8, ul: usize) -> i64;
        fn vco_open_part(ctx: u64, k: P, kl: usize, s: P, sl: usize, o: *mut u8, ol: usize) -> i64;
        fn vco_prove_holds(k: P, kl: usize, x: P, xl: usize, r: P, rl: usize, o: *mut u8, ol: usize, u: *mut u8, ul: usize) -> i64;
        fn vco_verify_holds(q: P, ql: usize, p: P, pl: usize, x: P, xl: usize) -> i64;
        fn vco_json(what: i64, t: P, tl: usize, o: *mut u8, ol: usize) -> i64;
        fn blood_last_trap_code() -> i32;
    }

    pub fn last_trap() -> i32 {
        unsafe { blood_last_trap_code() }
    }

    const ROOM: usize = 1 << 17;
    thread_local!(static BUF: std::cell::RefCell<Vec<u8>> = const { std::cell::RefCell::new(Vec::new()) });

    /// Nothing in the library writes no bytes: a 0 is a trap.
    fn out(f: impl FnOnce(*mut u8, usize) -> i64) -> Out {
        BUF.with_borrow_mut(|o| {
            o.resize(ROOM, 0xa5);
            let r = f(o.as_mut_ptr(), ROOM);
            if last_trap() != 0 || r == 0 {
                return Err(TRAPPED);
            }
            if r < 0 {
                return Err(r);
            }
            let v = o[..r as usize].to_vec();
            o[..r as usize].fill(0xa5);
            Ok(v)
        })
    }

    /// The answer, and how many random bytes were taken.
    fn drawn(f: impl FnOnce(*mut u8, usize, *mut u8, usize) -> i64) -> (Out, u64) {
        let mut u = [0u8; 8];
        let r = out(|o, ol| f(o, ol, u.as_mut_ptr(), 8));
        (r, u64::from_le_bytes(u))
    }

    /// A verdict or a small number, or a code.
    fn number(r: i64) -> i64 { if last_trap() != 0 || r == 0 { TRAPPED } else { r } }

    pub fn is_cosigner(id: u8) -> i64 { number(unsafe { vco_is_cosigner(id) }) }
    pub fn next_id(q: &[u8]) -> i64 { number(unsafe { vco_next_id(q.as_ptr(), q.len()) }) }
    pub fn enroll_part(k: &[u8], p: &[u8], id: u8, s: &[u8; 32]) -> Out {
        out(|o, ol| unsafe { vco_enroll_part(k.as_ptr(), k.len(), p.as_ptr(), p.len(), id, s.as_ptr(), 32, o, ol) })
    }
    pub fn enroll_finish(id: u8, q: &[u8], p: &[u8]) -> Out {
        out(|o, ol| unsafe { vco_enroll_finish(id, q.as_ptr(), q.len(), p.as_ptr(), p.len(), o, ol) })
    }
    pub fn with_cosigner(q: &[u8], id: u8) -> Out { out(|o, ol| unsafe { vco_public(0, q.as_ptr(), q.len(), id, o, ol) }) }
    pub fn without_cosigner(q: &[u8], id: u8) -> Out { out(|o, ol| unsafe { vco_public(1, q.as_ptr(), q.len(), id, o, ol) }) }
    pub fn seal_part(p: &[u8], k: &[u8], r: &[u8]) -> (Out, u64) {
        drawn(|o, ol, u, ul| unsafe { vco_seal_part(p.as_ptr(), p.len(), k.as_ptr(), k.len(), r.as_ptr(), r.len(), o, ol, u, ul) })
    }
    pub fn open_part(ctx: u64, k: &[u8], s: &[u8]) -> Out {
        out(|o, ol| unsafe { vco_open_part(ctx, k.as_ptr(), k.len(), s.as_ptr(), s.len(), o, ol) })
    }
    pub fn prove_holds(k: &[u8], x: &[u8], r: &[u8]) -> (Out, u64) {
        drawn(|o, ol, u, ul| unsafe { vco_prove_holds(k.as_ptr(), k.len(), x.as_ptr(), x.len(), r.as_ptr(), r.len(), o, ol, u, ul) })
    }
    pub fn verify_holds(q: &[u8], p: &[u8], x: &[u8]) -> i64 {
        number(unsafe { vco_verify_holds(q.as_ptr(), q.len(), p.as_ptr(), p.len(), x.as_ptr(), x.len()) })
    }
    pub fn json(what: i64, t: &[u8]) -> Out { out(|o, ol| unsafe { vco_json(what, t.as_ptr(), t.len(), o, ol) }) }
}

pub mod rust {
    use super::core_group::group::{self, VaultCurve};
    use super::*;
    use core::convert::Infallible;
    use p256::elliptic_curve::ff::{Field, PrimeField};
    use p256::elliptic_curve::group::Group;
    use rand_core::{TryCryptoRng, TryRng};
    use vulti_core::Error;

    pub fn code(e: Error) -> i64 {
        match e {
            Error::BadDeviceId => BAD_DEVICE_ID,
            Error::BadThreshold => -2_000_000,
            Error::BadPoint => -3_000_000,
            Error::BadDealing(d) => -4_000_000 - d as i64,
            Error::BadShare(d) => -5_000_000 - d as i64,
            Error::Missing(d) => -6_000_000 - d as i64,
            Error::GroupKeyChanged => -7_000_000,
            Error::EpochMismatch => -8_000_000,
            Error::BadPartial(d) => -13_000_000 - d as i64,
            Error::NotEnoughDevices { need, have } => -9_000_000 - 1000 * need as i64 - have as i64,
            Error::Malformed => -14_000_000,
            Error::Decrypt => -15_000_000,
            Error::DeviceKey(_) => -16_000_000,
            _ => OTHER,
        }
    }

    /// The caller's random bytes, in order: what blood/shares' `Given` is.
    /// Rust's generator cannot fail, so when the bytes run out it gives
    /// zeros and remembers (`dry`): the answer is then NO_RANDOM.
    pub struct Given<'a> {
        bytes: &'a [u8],
        at: usize,
        dry: bool,
    }
    impl TryRng for Given<'_> {
        type Error = Infallible;
        fn try_next_u32(&mut self) -> Result<u32, Infallible> { unreachable!("no module asks for a u32") }
        fn try_next_u64(&mut self) -> Result<u64, Infallible> { unreachable!("no module asks for a u64") }
        fn try_fill_bytes(&mut self, dst: &mut [u8]) -> Result<(), Infallible> {
            let from = self.at;
            self.at += dst.len();
            match self.bytes.get(from..from + dst.len()) {
                Some(b) => dst.copy_from_slice(b),
                None => { dst.fill(0); self.dry = true; }
            }
            Ok(())
        }
    }
    impl TryCryptoRng for Given<'_> {}

    fn drawn(bytes: &[u8], f: impl FnOnce(&mut Given) -> Out) -> (Out, u64) {
        let mut g = Given { bytes, at: 0, dry: false };
        let r = f(&mut g);
        (if g.dry { Err(NO_RANDOM) } else { r }, g.at as u64)
    }

    pub fn check_ids(ids: &[u8]) -> i64 {
        group::check_ids(ids).map_or_else(code, |_| 1)
    }

    fn scalar<C: VaultCurve>(b: &[u8]) -> Result<C::Scalar, i64> {
        let mut r = <C::Scalar as PrimeField>::Repr::default();
        if b.len() != r.as_ref().len() { return Err(BAD_SCALAR); }
        r.as_mut().copy_from_slice(b);
        Option::<C::Scalar>::from(C::Scalar::from_repr(r)).ok_or(BAD_SCALAR)
    }
    fn bytes<C: VaultCurve>(s: C::Scalar) -> Vec<u8> { s.to_repr().as_ref().to_vec() }

    fn text(b: &[u8]) -> Result<&str, i64> { std::str::from_utf8(b).map_err(|_| BAD_JSON) }
    fn read<T: serde::de::DeserializeOwned>(b: &[u8]) -> Result<T, i64> {
        // From a slice, as the core reads what is stored and sent.
        serde_json::from_slice(b).map_err(|_| BAD_JSON)
    }
    fn write<T: serde::Serialize>(v: &T) -> Vec<u8> { serde_json::to_vec(v).unwrap() }

    fn group_on<C: VaultCurve>(op: i64, a: &[u8], b: &[u8], decode: fn(&[u8]) -> vulti_core::Result<C::Public>) -> Out {
        Ok(match op {
            1 => C::encode(&decode(a).map_err(code)?),
            2 => bytes::<C>(group::id_scalar::<C>(a[0]).map_err(code)?),
            3 => bytes::<C>(group::lagrange_at_zero::<C>(a[0], b).map_err(code)?),
            4 => bytes::<C>(group::lagrange_at::<C>(a[0], b, a[1]).map_err(code)?),
            5 => {
                let (mut parts, mut b) = (vec![], b);
                while !b.is_empty() {
                    let n = u32::from_le_bytes(b[..4].try_into().unwrap()) as usize;
                    parts.push(&b[4..4 + n]);
                    b = &b[4 + n..];
                }
                bytes::<C>(C::hash_to_scalar(a, &parts))
            }
            6 => C::encode(&C::public(C::Point::generator() * scalar::<C>(a)?).map_err(code)?),
            7 => bytes::<C>(scalar::<C>(a)?),
            8 => write(&decode(a).map_err(code)?),
            9 => { text(a)?; C::encode(&read::<C::Public>(a)?) }
            10 => write(&scalar::<C>(a)?),
            11 => bytes::<C>(read::<C::Scalar>(a)?),
            _ => return Err(BAD_ARG),
        })
    }

    pub fn group(c: i64, op: i64, a: &[u8], b: &[u8]) -> Out {
        match c {
            256 => group_on::<p256::NistP256>(op, a, b, group::dec),
            384 => group_on::<p384::NistP384>(op, a, b, |b| p384::PublicKey::from_sec1_bytes(b).map_err(|_| Error::BadPoint)),
            _ => group_on::<group::Ed25519>(op, a, b, group::EdPublic::from_bytes),
        }
    }

    pub fn random_scalar(c: i64, r: &[u8]) -> (Out, u64) {
        drawn(r, |g| Ok(match c {
            256 => p256::Scalar::random(g).to_repr().to_vec(),
            384 => p384::Scalar::random(g).to_repr().to_vec(),
            // By the trait, as the core calls it (`C::Scalar::random`).
            _ => <curve25519_dalek::Scalar as Field>::random(g).to_bytes().to_vec(),
        }))
    }

    /// sharing.rs on one curve. A macro, as the core's `VaultCurve` cannot be
    /// named from outside.
    macro_rules! side {
        ($name:ident, $curve:ty, $scalar:ty, $here:ty) => {
            pub mod $name {
                use super::*;
                use std::collections::BTreeMap;
                use vulti_core::sharing::*;

                fn dealt((secret, dealing): (DealerSecret<$curve>, Dealing<$curve>), to: &[u8]) -> Vec<u8> {
                    let mut o = vec![];
                    for &id in to {
                        match secret.share_for(id) {
                            Ok(s) => { o.push(0); o.extend(bytes::<$here>(s)); }
                            Err(e) => {
                                assert_eq!(code(e), BAD_DEVICE_ID);
                                o.push(1);
                                o.extend(bytes::<$here>(<$scalar>::ZERO));
                            }
                        }
                    }
                    o.extend(write(&dealing));
                    o
                }
                pub fn dkg_deal(d: u8, t: u8, x: &[u8], r: &[u8], to: &[u8]) -> (Out, u64) {
                    drawn(r, |g| Ok(dealt(dkg_deal_on::<$curve>(d, t, x, g).map_err(code)?, to)))
                }
                pub fn reshare_deal(k: &[u8], p: &[u8], t: u8, r: &[u8], to: &[u8]) -> (Out, u64) {
                    drawn(r, |g| {
                        let k: KeyShare<$curve> = read(k)?;
                        Ok(dealt(vulti_core::sharing::reshare_deal(&k, p, t, g).map_err(code)?, to))
                    })
                }
                fn mine(s: &[u8]) -> Result<BTreeMap<u8, $scalar>, i64> {
                    let one = 1 + bytes::<$here>(<$scalar>::ZERO).len();
                    s.chunks(one).map(|r| Ok((r[0], scalar::<$here>(&r[1..])?))).collect()
                }
                pub fn dkg_finalize(me: u8, t: u8, dealers: Option<&[u8]>, m: &[u8], x: &[u8], j: &[u8], s: &[u8]) -> Out {
                    let all: Vec<Dealing<$curve>> = read(j)?;
                    let s = mine(s)?;
                    let k = match dealers {
                        None => vulti_core::sharing::dkg_finalize(me, t, m, x, &all, &s),
                        Some(d) => dkg_finalize_from(me, t, d, m, x, &all, &s),
                    };
                    Ok(write(&k.map_err(code)?))
                }
                pub fn reshare_finalize(me: u8, q: &[u8], p: &[u8], t: u8, m: &[u8], j: &[u8], s: &[u8]) -> Out {
                    let old: PublicShares<$curve> = read(q)?;
                    let all: Vec<Dealing<$curve>> = read(j)?;
                    let s = mine(s)?;
                    Ok(write(&vulti_core::sharing::reshare_finalize(me, &old, p, t, m, &all, &s).map_err(code)?))
                }
            }
        };
    }
    side!(c256, p256::NistP256, p256::Scalar, p256::NistP256);
    side!(c384, p384::NistP384, p384::Scalar, p384::NistP384);
    side!(ced, vulti_core::Ed25519, curve25519_dalek::Scalar, group::Ed25519);

    macro_rules! on {
        ($c:expr, $f:ident ( $($a:expr),* )) => {
            match $c { 256 => c256::$f($($a),*), 384 => c384::$f($($a),*), _ => ced::$f($($a),*) }
        };
    }
    pub fn dkg_deal(c: i64, d: u8, t: u8, x: &[u8], r: &[u8], to: &[u8]) -> (Out, u64) { on!(c, dkg_deal(d, t, x, r, to)) }
    pub fn reshare_deal(c: i64, k: &[u8], p: &[u8], t: u8, r: &[u8], to: &[u8]) -> (Out, u64) { on!(c, reshare_deal(k, p, t, r, to)) }
    #[allow(clippy::too_many_arguments)]
    pub fn dkg_finalize(c: i64, me: u8, t: u8, d: Option<&[u8]>, m: &[u8], x: &[u8], j: &[u8], s: &[u8]) -> Out { on!(c, dkg_finalize(me, t, d, m, x, j, s)) }
    #[allow(clippy::too_many_arguments)]
    pub fn reshare_finalize(c: i64, me: u8, q: &[u8], p: &[u8], t: u8, m: &[u8], j: &[u8], s: &[u8]) -> Out { on!(c, reshare_finalize(me, q, p, t, m, j, s)) }
    type Public = vulti_core::sharing::PublicShares;
    type Share = vulti_core::sharing::KeyShare;
    use vulti_core::cosign::{self, EnrollPart, HoldsShare};

    pub fn is_cosigner(id: u8) -> i64 { if cosign::is_cosigner(id) { 1 } else { 2 } }
    pub fn next_id(q: &[u8]) -> i64 {
        read::<Public>(q).and_then(|q| cosign::next_id(&q).map_err(code)).map_or_else(|c| c, i64::from)
    }
    pub fn enroll_part(k: &[u8], p: &[u8], id: u8, s: &[u8; 32]) -> Out {
        Ok(write(&cosign::enroll_part(&read::<Share>(k)?, p, id, s).map_err(code)?))
    }
    pub fn enroll_finish(id: u8, q: &[u8], p: &[u8]) -> Out {
        let q = read::<Public>(q)?;
        Ok(write(&cosign::enroll_finish(id, &q, &read::<Vec<EnrollPart>>(p)?).map_err(code)?))
    }
    pub fn with_cosigner(q: &[u8], id: u8) -> Out { Ok(write(&cosign::with_cosigner(&read::<Public>(q)?, id).map_err(code)?)) }
    pub fn without_cosigner(q: &[u8], id: u8) -> Out { Ok(write(&cosign::without_cosigner(&read::<Public>(q)?, id))) }
    pub fn seal_part(p: &[u8], k: &[u8], r: &[u8]) -> (Out, u64) {
        drawn(r, |g| {
            let k = group::dec(k).map_err(code)?;
            cosign::seal_part(&read::<EnrollPart>(p)?, &k, g).map_err(code)
        })
    }

    struct HostKey(u64);
    impl vulti_core::quick::DeviceKey for HostKey {
        fn ecdh(&self, peer: &p256::PublicKey) -> vulti_core::Result<[u8; 32]> {
            use p256::elliptic_curve::sec1::ToSec1Point;
            let mut x = [0u8; 32];
            if host::ecdh(self.0, peer.to_sec1_point(false).as_bytes(), &mut x) != 0 { return Err(Error::DeviceKey(String::new())) }
            Ok(x)
        }
    }
    pub fn open_part(ctx: u64, k: &[u8], s: &[u8]) -> Out {
        let k = group::dec(k).map_err(code)?;
        Ok(write(&cosign::open_part(&HostKey(ctx), &k, s).map_err(code)?))
    }
    pub fn prove_holds(k: &[u8], x: &[u8], r: &[u8]) -> (Out, u64) {
        drawn(r, |g| Ok(write(&cosign::prove_holds(&read::<Share>(k)?, x, g).map_err(code)?)))
    }
    pub fn verify_holds(q: &[u8], p: &[u8], x: &[u8]) -> i64 {
        let go = || cosign::verify_holds(&read::<Public>(q)?, &read::<HoldsShare>(p)?, x).map_err(code);
        go().map_or_else(|c| c, |_| 1)
    }
    pub fn json(what: i64, t: &[u8]) -> Out {
        Ok(if what == 0 { write(&read::<EnrollPart>(t)?) } else { write(&read::<HoldsShare>(t)?) })
    }

    /// The order, minus `d`, as an encoded scalar would be: for edges.
    pub fn order_minus(c: i64, d: u8) -> Vec<u8> {
        fn of<S: PrimeField>(d: u8) -> Vec<u8> { (S::ZERO - S::from(d as u64)).to_repr().as_ref().to_vec() }
        // Of d = 0: the order itself is one more than its largest number.
        let mut v = match c { 256 => of::<p256::Scalar>(d.max(1)), 384 => of::<p384::Scalar>(d.max(1)), _ => of::<curve25519_dalek::Scalar>(d.max(1)) };
        if d == 0 {
            // No order ends in ff: one more never carries.
            let i = if c == 25519 { 0 } else { v.len() - 1 };
            v[i] += 1;
        }
        v
    }
}

/// xoshiro256** seeded by splitmix64: the cases, not a secret.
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
    /// 0..=max, near enough to even for test choices.
    pub fn upto(&mut self, max: u64) -> u64 {
        ((self.u64() as u128 * (max as u128 + 1)) >> 64) as u64
    }
    pub fn bytes(&mut self, n: usize) -> Vec<u8> {
        let mut v = vec![0u8; n];
        for c in v.chunks_mut(8) {
            let w = self.u64().to_le_bytes();
            c.copy_from_slice(&w[..c.len()]);
        }
        v
    }
    pub fn pick<'a, T>(&mut self, of: &'a [T]) -> &'a T { &of[self.upto(of.len() as u64 - 1) as usize] }
}

pub fn unhex(s: &str) -> Vec<u8> {
    (0..s.len() / 2).map(|i| u8::from_str_radix(&s[2 * i..2 * i + 2], 16).unwrap()).collect()
}

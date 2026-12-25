//! EXPERIMENT (reports/crypto/{group,rng,sharing}.md). Two sides of the same
//! operations: [`blood`], the functions blood/shares exports, and [`rust`],
//! the real modules of vulti-core:
//!
//! * sharing.rs through its public functions;
//! * rng.rs `OsRng` itself, its `getrandom` fed the bytes of the case;
//! * group.rs, a private module, as the FILE of the pinned checkout compiled
//!   into this crate unchanged ([`core_group`], build.rs).
//!
//! `KeyShare.secret` is private to the core: key shares cross as serde JSON,
//! which is also how they are stored.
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

pub mod blood {
    use super::*;

    type P = *const u8;
    extern "C" {
        fn vsh_rng(kind: i64, n: u64, r: P, rl: usize, o: *mut u8, ol: usize, u: *mut u8, ul: usize) -> i64;
        fn vsh_system(o: *mut u8, ol: usize) -> i64;
        fn vsh_check_ids(i: P, il: usize) -> i64;
        fn vsh_group(c: i64, op: i64, a: P, al: usize, b: P, bl: usize, o: *mut u8, ol: usize) -> i64;
        fn vsh_random_scalar(c: i64, r: P, rl: usize, o: *mut u8, ol: usize, u: *mut u8, ul: usize) -> i64;
        fn vsh_dkg_deal(c: i64, d: u8, t: u8, x: P, xl: usize, r: P, rl: usize, to: P, tl: usize, o: *mut u8, ol: usize, u: *mut u8, ul: usize) -> i64;
        fn vsh_reshare_deal(c: i64, k: P, kl: usize, p: P, pl: usize, t: u8, r: P, rl: usize, to: P, tl: usize, o: *mut u8, ol: usize, u: *mut u8, ul: usize) -> i64;
        fn vsh_dkg_finalize(c: i64, mode: i64, me: u8, t: u8, d: P, dl: usize, m: P, ml: usize, x: P, xl: usize, j: P, jl: usize, s: P, sl: usize, o: *mut u8, ol: usize) -> i64;
        fn vsh_reshare_finalize(c: i64, me: u8, q: P, ql: usize, p: P, pl: usize, t: u8, m: P, ml: usize, j: P, jl: usize, s: P, sl: usize, o: *mut u8, ol: usize) -> i64;
        fn vsh_share_at(c: i64, op: i64, q: P, ql: usize, id: u8, o: *mut u8, ol: usize) -> i64;
        fn vsh_json(c: i64, what: i64, t: P, tl: usize, o: *mut u8, ol: usize) -> i64;
        fn vsh_with(c: i64, anew: i64, t: P, tl: usize, k: P, kl: usize, s: P, sl: usize, o: *mut u8, ol: usize) -> i64;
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

    pub fn rng(kind: i64, n: usize, random: &[u8]) -> (Out, u64) {
        drawn(|o, ol, u, ul| unsafe { vsh_rng(kind, n as u64, random.as_ptr(), random.len(), o, ol, u, ul) })
    }
    pub fn system(o: &mut [u8]) -> i64 {
        unsafe { vsh_system(o.as_mut_ptr(), o.len()) }
    }
    pub fn check_ids(ids: &[u8]) -> i64 {
        let r = unsafe { vsh_check_ids(ids.as_ptr(), ids.len()) };
        if last_trap() != 0 { TRAPPED } else { r }
    }
    pub fn group(c: i64, op: i64, a: &[u8], b: &[u8]) -> Out {
        out(|o, ol| unsafe { vsh_group(c, op, a.as_ptr(), a.len(), b.as_ptr(), b.len(), o, ol) })
    }
    pub fn random_scalar(c: i64, r: &[u8]) -> (Out, u64) {
        drawn(|o, ol, u, ul| unsafe { vsh_random_scalar(c, r.as_ptr(), r.len(), o, ol, u, ul) })
    }
    pub fn dkg_deal(c: i64, d: u8, t: u8, x: &[u8], r: &[u8], to: &[u8]) -> (Out, u64) {
        drawn(|o, ol, u, ul| unsafe { vsh_dkg_deal(c, d, t, x.as_ptr(), x.len(), r.as_ptr(), r.len(), to.as_ptr(), to.len(), o, ol, u, ul) })
    }
    pub fn reshare_deal(c: i64, k: &[u8], p: &[u8], t: u8, r: &[u8], to: &[u8]) -> (Out, u64) {
        drawn(|o, ol, u, ul| unsafe { vsh_reshare_deal(c, k.as_ptr(), k.len(), p.as_ptr(), p.len(), t, r.as_ptr(), r.len(), to.as_ptr(), to.len(), o, ol, u, ul) })
    }
    /// `dealers` None: `dkg_finalize`; else `dkg_finalize_from`.
    #[allow(clippy::too_many_arguments)]
    pub fn dkg_finalize(c: i64, me: u8, t: u8, dealers: Option<&[u8]>, m: &[u8], x: &[u8], j: &[u8], s: &[u8]) -> Out {
        let d = dealers.unwrap_or(&[]);
        out(|o, ol| unsafe { vsh_dkg_finalize(c, dealers.is_some() as i64, me, t, d.as_ptr(), d.len(), m.as_ptr(), m.len(), x.as_ptr(), x.len(), j.as_ptr(), j.len(), s.as_ptr(), s.len(), o, ol) })
    }
    #[allow(clippy::too_many_arguments)]
    pub fn reshare_finalize(c: i64, me: u8, q: &[u8], p: &[u8], t: u8, m: &[u8], j: &[u8], s: &[u8]) -> Out {
        out(|o, ol| unsafe { vsh_reshare_finalize(c, me, q.as_ptr(), q.len(), p.as_ptr(), p.len(), t, m.as_ptr(), m.len(), j.as_ptr(), j.len(), s.as_ptr(), s.len(), o, ol) })
    }
    pub fn share_at(c: i64, op: i64, q: &[u8], id: u8) -> Out {
        out(|o, ol| unsafe { vsh_share_at(c, op, q.as_ptr(), q.len(), id, o, ol) })
    }
    pub fn json(c: i64, what: i64, t: &[u8]) -> Out {
        out(|o, ol| unsafe { vsh_json(c, what, t.as_ptr(), t.len(), o, ol) })
    }
    pub fn with(c: i64, t: &[u8], pq: &[u8], sign: &[u8]) -> Out {
        out(|o, ol| unsafe { vsh_with(c, 0, t.as_ptr(), t.len(), pq.as_ptr(), pq.len(), sign.as_ptr(), sign.len(), o, ol) })
    }
    pub fn parts(c: i64, t: &[u8], pq: &[u8], sign: &[u8]) -> Out {
        out(|o, ol| unsafe { vsh_with(c, 1, t.as_ptr(), t.len(), pq.as_ptr(), pq.len(), sign.as_ptr(), sign.len(), o, ol) })
    }
}

/// Where the core's `getrandom::fill` gets its bytes: the stream of the case,
/// when one is set on this thread; else /dev/urandom.
pub mod system {
    use std::cell::RefCell;
    use std::io::Read;

    thread_local!(static FED: RefCell<Option<(Vec<u8>, usize)>> = const { RefCell::new(None) });

    #[no_mangle]
    unsafe extern "Rust" fn __getrandom_v03_custom(dest: *mut u8, len: usize) -> Result<(), getrandom::Error> {
        let dst = std::slice::from_raw_parts_mut(dest, len);
        FED.with_borrow_mut(|f| match f {
            Some((bytes, at)) => {
                let from = *at;
                *at += len;
                match bytes.get(from..from + len) {
                    Some(b) => { dst.copy_from_slice(b); Ok(()) }
                    None => Err(getrandom::Error::UNSUPPORTED),
                }
            }
            None => std::fs::File::open("/dev/urandom").and_then(|mut u| u.read_exact(dst))
                .map_err(|_| getrandom::Error::UNSUPPORTED),
        })
    }

    /// Runs `f` with the system's generator giving `bytes`: its answer and
    /// how many it took.
    pub fn feed<T>(bytes: &[u8], f: impl FnOnce() -> T) -> (T, u64) {
        FED.set(Some((bytes.to_vec(), 0)));
        let r = f();
        (r, FED.take().unwrap().1 as u64)
    }
}

pub mod rust {
    use super::core_group::group::{self, VaultCurve};
    use super::*;
    use core::convert::Infallible;
    use p256::elliptic_curve::ff::{Field, PrimeField};
    use p256::elliptic_curve::group::Group;
    use rand_core::{Rng as _, TryCryptoRng, TryRng};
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
            Error::NotEnoughDevices { need, have } => -9_000_000 - 1000 * need as i64 - have as i64,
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

    /// rng.rs `OsRng`. It panics when the system fails: NO_RANDOM.
    pub fn rng(kind: i64, n: usize, random: &[u8]) -> (Out, u64) {
        let mut r = vulti_core::rng::OsRng;
        system::feed(random, || {
            std::panic::catch_unwind(move || match kind {
                4 => r.next_u32().to_le_bytes().to_vec(),
                8 => r.next_u64().to_le_bytes().to_vec(),
                _ => { let mut v = vec![0u8; n]; r.fill_bytes(&mut v); v }
            })
            .map_err(|_| NO_RANDOM)
        })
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

    /// The small operations, many times inside Rust: bench/loops_p384.blood.
    pub fn looped(c: i64, op: i64, a: &[u8], points: &[u8], acc: &mut [u8; 64]) {
        fn mix(acc: &mut [u8; 64], x: &[u8]) { for (a, x) in acc.iter_mut().zip(x) { *a ^= x } }
        fn on<C: VaultCurve>(op: i64, a: &[u8], points: &[u8], acc: &mut [u8; 64], decode: fn(&[u8]) -> vulti_core::Result<C::Public>) {
            let ids = [1u8, 2, 3];
            let one = points.len() / (a.len() / 64);
            let n = <C::Scalar as PrimeField>::Repr::default().as_ref().len();
            for (i, (x, p)) in a.chunks_exact(64).zip(points.chunks_exact(one)).enumerate() {
                let mut g = Given { bytes: x, at: 0, dry: false };
                match op {
                    0 => mix(acc, C::Scalar::random(&mut g).to_repr().as_ref()),
                    1 => mix(acc, scalar::<C>(&x[..n]).unwrap().to_repr().as_ref()),
                    2 => mix(acc, C::hash_to_scalar(b"tag", &[&x[..1], p, p, x]).to_repr().as_ref()),
                    3 => mix(acc, group::lagrange_at_zero::<C>(ids[i % 3], &ids).unwrap().to_repr().as_ref()),
                    4 => mix(acc, &C::encode(&decode(p).unwrap())),
                    5 => mix(acc, &C::encode(&C::public(C::Point::generator() * scalar::<C>(&x[..n]).unwrap()).unwrap())),
                    6 => { group::check_ids(&x[..3]).unwrap(); acc[0] ^= x[0] }
                    _ => unreachable!(),
                }
            }
        }
        match c {
            256 => on::<p256::NistP256>(op, a, points, acc, group::dec),
            384 => on::<p384::NistP384>(op, a, points, acc, |b| p384::PublicKey::from_sec1_bytes(b).map_err(|_| Error::BadPoint)),
            _ => on::<group::Ed25519>(op, a, points, acc, group::EdPublic::from_bytes),
        }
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
                pub fn share_at(op: i64, q: &[u8], id: u8) -> Out {
                    let p: PublicShares<$curve> = read(q)?;
                    // Its encoding, by way of JSON: the core's trait is private.
                    let enc = |v: &_| -> Vec<u8> { <$here>::encode(&read(&write(v)).unwrap()) };
                    if op == 1 {
                        return Ok(enc(&p.verification_share_at(id).map_err(code)?));
                    }
                    Ok(match p.verification_share(id) {
                        Some(v) => { let mut o = vec![1]; o.extend(enc(v)); o }
                        None => vec![0],
                    })
                }
                pub fn json(what: i64, t: &[u8]) -> Out {
                    Ok(match what {
                        0 => write(&read::<Dealing<$curve>>(t)?),
                        1 => write(&read::<Vec<Dealing<$curve>>>(t)?),
                        2 => write(&read::<PublicShares<$curve>>(t)?),
                        _ => write(&read::<KeyShare<$curve>>(t)?),
                    })
                }
                pub fn with(t: &[u8], pq: &[u8], sign: &[u8]) -> Out {
                    let mut k: KeyShare<$curve> = read(t)?;
                    if !pq.is_empty() { k = k.with_pq(scalar::<p256::NistP256>(pq)?); }
                    let s = if sign.is_empty() { None } else { Some(read::<KeyShare<vulti_core::Ed25519>>(sign)?) };
                    Ok(write(&k.with_sign(s)))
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
    pub fn share_at(c: i64, op: i64, q: &[u8], id: u8) -> Out { on!(c, share_at(op, q, id)) }
    pub fn json(c: i64, what: i64, t: &[u8]) -> Out { on!(c, json(what, t)) }
    pub fn with(c: i64, t: &[u8], pq: &[u8], sign: &[u8]) -> Out { on!(c, with(t, pq, sign)) }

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

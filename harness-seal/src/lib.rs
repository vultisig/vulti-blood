//! EXPERIMENT (reports/crypto/seal.md). Two sides of the same operations:
//! [`blood`], the functions blood/seal exports, and [`rust`], the real
//! modules `vulti_core::seal` and `vulti_core::pq_share`, driven through
//! their public functions. Both answer with the bytes, or one of the codes
//! below, and say how many random bytes they took.
//!
//! Nothing here prints a key, a share or a plaintext: a failing case is
//! named by its seed and number, which replay it.

pub const BAD_ARG: i64 = -101;
pub const TOO_SMALL: i64 = -102;
pub const MALFORMED: i64 = -111;
pub const DECRYPT: i64 = -112;
pub const BAD_POINT: i64 = -121;
pub const BAD_SCALAR: i64 = -122;
pub const BAD_DEVICE_ID: i64 = -131;
pub const BAD_THRESHOLD: i64 = -132;
pub const NO_RANDOM: i64 = -140;
pub const DEVICE_KEY: i64 = -141;
/// Not a code of the library: the call trapped.
pub const TRAPPED: i64 = -999;
/// Not a code of the library: an error of vulti-core none of these
/// functions should give.
pub const OTHER: i64 = -998;

/// The bytes an operation gives, or its code.
pub type Out = Result<Vec<u8>, i64>;

/// The host's device keys, which both sides ask: Blood through the C
/// function `vs_host_ecdh` it links to, Rust through `quick::DeviceKey`.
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

    /// What blood/seal's `Host.ecdh` is linked to.
    ///
    /// # Safety
    /// `peer` is `peer_len` bytes to read, `x` is `x_len` bytes to write.
    #[no_mangle]
    pub unsafe extern "C" fn vs_host_ecdh(ctx: u64, peer: *const u8, peer_len: usize, x: *mut u8, x_len: usize) -> i32 {
        ecdh(ctx, std::slice::from_raw_parts(peer, peer_len), std::slice::from_raw_parts_mut(x, x_len))
    }
}

pub mod blood {
    use super::{Out, TRAPPED};

    extern "C" {
        fn vs_public(b: *const u8, bl: usize, o: *mut u8, ol: usize) -> i64;
        fn vs_public_of_secret(s: *const u8, sl: usize, o: *mut u8, ol: usize) -> i64;
        fn vs_random_scalar(r: *const u8, rl: usize, o: *mut u8, ol: usize, u: *mut u8, ul: usize) -> i64;
        fn vs_seal(
            to: *const u8, tl: usize, a: *const u8, al: usize, p: *const u8, pl: usize, r: *const u8, rl: usize,
            o: *mut u8, ol: usize, u: *mut u8, ul: usize,
        ) -> i64;
        fn vs_ephemeral(s: *const u8, sl: usize, o: *mut u8, ol: usize) -> i64;
        fn vs_open_shared(
            sh: *const u8, shl: usize, to: *const u8, tl: usize, a: *const u8, al: usize, s: *const u8, sl: usize,
            o: *mut u8, ol: usize,
        ) -> i64;
        fn vs_open_x(
            x: *const u8, xl: usize, to: *const u8, tl: usize, a: *const u8, al: usize, s: *const u8, sl: usize,
            o: *mut u8, ol: usize,
        ) -> i64;
        fn vs_open_secret(k: *const u8, kl: usize, a: *const u8, al: usize, s: *const u8, sl: usize, o: *mut u8, ol: usize) -> i64;
        fn vs_open_device(ctx: u64, to: *const u8, tl: usize, a: *const u8, al: usize, s: *const u8, sl: usize, o: *mut u8, ol: usize) -> i64;
        fn vs_deal(
            k: *const u8, kl: usize, t: i64, m: *const u8, ml: usize, r: *const u8, rl: usize, o: *mut u8, ol: usize,
            u: *mut u8, ul: usize,
        ) -> i64;
        fn vs_reshare_part(
            me: i64, k: *const u8, kl: usize, p: *const u8, pl: usize, t: i64, m: *const u8, ml: usize, r: *const u8,
            rl: usize, o: *mut u8, ol: usize, u: *mut u8, ul: usize,
        ) -> i64;
        fn vs_poly(
            mode: i64, me: i64, k: *const u8, kl: usize, p: *const u8, pl: usize, t: i64, r: *const u8, rl: usize,
            q: *const u8, ql: usize, o: *mut u8, ol: usize, u: *mut u8, ul: usize,
        ) -> i64;
        fn vs_sum(p: *const u8, pl: usize, o: *mut u8, ol: usize) -> i64;
        fn vs_interpolate(s: *const u8, sl: usize, o: *mut u8, ol: usize) -> i64;
        fn vs_repeat(op: i64, times: i64, t: i64, s: *const u8, sl: usize, ids: *const u8, il: usize, o: *mut u8, ol: usize) -> i64;
        fn blood_last_trap_code() -> i32;
    }

    /// The trap code of the last call on this thread (0: none).
    pub fn last_trap() -> i32 {
        unsafe { blood_last_trap_code() }
    }

    /// The room is filled with a pattern first, so bytes that were not
    /// written do not pass for an answer. A 0 is an answer (an empty
    /// plaintext) only when nothing trapped.
    fn out(cap: usize, f: impl FnOnce(*mut u8, usize) -> i64) -> Out {
        let mut o = vec![0xa5u8; cap];
        let r = f(o.as_mut_ptr(), cap);
        let r = if last_trap() != 0 { TRAPPED } else { r };
        if r < 0 {
            return Err(r);
        }
        o.truncate(r as usize);
        Ok(o)
    }

    fn out_used(cap: usize, f: impl FnOnce(*mut u8, usize, *mut u8) -> i64) -> (Out, u64) {
        // Zero: a call refused before the generator is made takes none.
        let mut used = [0u8; 8];
        let u = used.as_mut_ptr();
        let o = out(cap, |o, ol| f(o, ol, u));
        (o, u64::from_le_bytes(used))
    }

    /// For the benchmark: `op` `times` times inside the library.
    pub fn repeat(op: i64, times: u32, t: u8, s: &[u8], ids: &[u8]) -> Out {
        out(32, |o, ol| unsafe { vs_repeat(op, times as i64, t as i64, s.as_ptr(), s.len(), ids.as_ptr(), ids.len(), o, ol) })
    }

    pub fn public(b: &[u8]) -> Out {
        out(33, |o, ol| unsafe { vs_public(b.as_ptr(), b.len(), o, ol) })
    }

    pub fn public_of_secret(s: &[u8]) -> Out {
        out(33, |o, ol| unsafe { vs_public_of_secret(s.as_ptr(), s.len(), o, ol) })
    }

    pub fn random_scalar(random: &[u8]) -> (Out, u64) {
        out_used(32, |o, ol, u| unsafe { vs_random_scalar(random.as_ptr(), random.len(), o, ol, u, 8) })
    }

    pub fn seal(to: &[u8], aad: &[u8], plain: &[u8], random: &[u8]) -> (Out, u64) {
        out_used(plain.len() + 49, |o, ol, u| unsafe {
            vs_seal(to.as_ptr(), to.len(), aad.as_ptr(), aad.len(), plain.as_ptr(), plain.len(), random.as_ptr(), random.len(), o, ol, u, 8)
        })
    }

    pub fn ephemeral(sealed: &[u8]) -> Out {
        out(33, |o, ol| unsafe { vs_ephemeral(sealed.as_ptr(), sealed.len(), o, ol) })
    }

    pub fn open_shared(shared: &[u8], to: &[u8], aad: &[u8], sealed: &[u8]) -> Out {
        out(sealed.len(), |o, ol| unsafe {
            vs_open_shared(shared.as_ptr(), shared.len(), to.as_ptr(), to.len(), aad.as_ptr(), aad.len(), sealed.as_ptr(), sealed.len(), o, ol)
        })
    }

    pub fn open_x(x: &[u8], to: &[u8], aad: &[u8], sealed: &[u8]) -> Out {
        out(sealed.len(), |o, ol| unsafe {
            vs_open_x(x.as_ptr(), x.len(), to.as_ptr(), to.len(), aad.as_ptr(), aad.len(), sealed.as_ptr(), sealed.len(), o, ol)
        })
    }

    pub fn open_secret(secret: &[u8], aad: &[u8], sealed: &[u8]) -> Out {
        out(sealed.len(), |o, ol| unsafe {
            vs_open_secret(secret.as_ptr(), secret.len(), aad.as_ptr(), aad.len(), sealed.as_ptr(), sealed.len(), o, ol)
        })
    }

    pub fn open_device(ctx: u64, own: &[u8], aad: &[u8], sealed: &[u8]) -> Out {
        out(sealed.len(), |o, ol| unsafe {
            vs_open_device(ctx, own.as_ptr(), own.len(), aad.as_ptr(), aad.len(), sealed.as_ptr(), sealed.len(), o, ol)
        })
    }

    pub fn deal(k: &[u8], threshold: i64, members: &[u8], random: &[u8]) -> (Out, u64) {
        out_used(33 * members.len(), |o, ol, u| unsafe {
            vs_deal(k.as_ptr(), k.len(), threshold, members.as_ptr(), members.len(), random.as_ptr(), random.len(), o, ol, u, 8)
        })
    }

    pub fn reshare_part(me: i64, k: &[u8], participants: &[u8], threshold: i64, members: &[u8], random: &[u8]) -> (Out, u64) {
        out_used(33 * members.len(), |o, ol, u| unsafe {
            vs_reshare_part(
                me, k.as_ptr(), k.len(), participants.as_ptr(), participants.len(), threshold, members.as_ptr(),
                members.len(), random.as_ptr(), random.len(), o, ol, u, 8,
            )
        })
    }

    pub fn poly(mode: i64, me: i64, k: &[u8], participants: &[u8], threshold: i64, random: &[u8], queries: &[u8]) -> (Out, u64) {
        out_used(32 + 33 * queries.len(), |o, ol, u| unsafe {
            vs_poly(
                mode, me, k.as_ptr(), k.len(), participants.as_ptr(), participants.len(), threshold, random.as_ptr(),
                random.len(), queries.as_ptr(), queries.len(), o, ol, u, 8,
            )
        })
    }

    pub fn sum(parts: &[u8]) -> Out {
        out(32, |o, ol| unsafe { vs_sum(parts.as_ptr(), parts.len(), o, ol) })
    }

    pub fn interpolate(shares: &[u8]) -> Out {
        out(32, |o, ol| unsafe { vs_interpolate(shares.as_ptr(), shares.len(), o, ol) })
    }
}

pub mod rust {
    use super::*;
    use core::convert::Infallible;
    use p256::elliptic_curve::ff::PrimeField;
    use p256::elliptic_curve::sec1::ToSec1Point;
    use p256::elliptic_curve::Field;
    use rand_core::{TryCryptoRng, TryRng};
    use std::collections::BTreeMap;
    use vulti_core::quick::DeviceKey;
    use vulti_core::{pq_share, seal, Error, PublicKey, Scalar};

    /// The caller's random bytes, in order: what blood/seal's `Given` is.
    /// Rust's generator cannot fail, so when the bytes run out it gives
    /// zeros and remembers (`dry`): the answer is then NO_RANDOM.
    pub struct Given<'a> {
        bytes: &'a [u8],
        pub at: usize,
        pub dry: bool,
    }

    impl<'a> Given<'a> {
        pub fn new(bytes: &'a [u8]) -> Self {
            Given { bytes, at: 0, dry: false }
        }
    }

    impl TryRng for Given<'_> {
        type Error = Infallible;
        fn try_next_u32(&mut self) -> Result<u32, Infallible> {
            let mut b = [0u8; 4];
            self.try_fill_bytes(&mut b)?;
            Ok(u32::from_le_bytes(b))
        }
        fn try_next_u64(&mut self) -> Result<u64, Infallible> {
            let mut b = [0u8; 8];
            self.try_fill_bytes(&mut b)?;
            Ok(u64::from_le_bytes(b))
        }
        fn try_fill_bytes(&mut self, dst: &mut [u8]) -> Result<(), Infallible> {
            if self.dry || self.at + dst.len() > self.bytes.len() {
                if !self.dry {
                    // As Blood counts: the bytes that were asked for.
                    self.at += dst.len();
                }
                self.dry = true;
                dst.fill(0);
                return Ok(());
            }
            dst.copy_from_slice(&self.bytes[self.at..self.at + dst.len()]);
            self.at += dst.len();
            Ok(())
        }
    }

    impl TryCryptoRng for Given<'_> {}

    pub fn code(e: Error) -> i64 {
        match e {
            Error::BadDeviceId => BAD_DEVICE_ID,
            Error::BadThreshold => BAD_THRESHOLD,
            Error::BadPoint => BAD_POINT,
            Error::Malformed => MALFORMED,
            Error::Decrypt => DECRYPT,
            Error::DeviceKey(_) => DEVICE_KEY,
            _ => OTHER,
        }
    }

    /// group.rs `dec`, which is private: the same call.
    fn dec(b: &[u8]) -> Result<PublicKey, i64> {
        PublicKey::from_sec1_bytes(b).map_err(|_| BAD_POINT)
    }

    fn enc(p: &PublicKey) -> Vec<u8> {
        p.to_sec1_point(true).as_bytes().to_vec()
    }

    /// `Scalar::from_repr`.
    fn scalar(b: &[u8]) -> Result<Scalar, i64> {
        let b: [u8; 32] = b.try_into().map_err(|_| BAD_SCALAR)?;
        Option::<Scalar>::from(Scalar::from_repr(b.into())).ok_or(BAD_SCALAR)
    }

    fn bytes(s: &Scalar) -> [u8; 32] {
        s.to_repr().into()
    }

    /// Hands out the same bytes at every call.
    struct Same<'a>(&'a [u8]);

    impl TryRng for Same<'_> {
        type Error = Infallible;
        fn try_next_u32(&mut self) -> Result<u32, Infallible> {
            Ok(u32::from_le_bytes(self.0[..4].try_into().unwrap()))
        }
        fn try_next_u64(&mut self) -> Result<u64, Infallible> {
            Ok(u64::from_le_bytes(self.0[..8].try_into().unwrap()))
        }
        fn try_fill_bytes(&mut self, dst: &mut [u8]) -> Result<(), Infallible> {
            dst.copy_from_slice(&self.0[..dst.len()]);
            Ok(())
        }
    }

    impl TryCryptoRng for Same<'_> {}

    /// For the benchmark: what blood/seal's `vs_repeat` does.
    pub fn repeat(op: i64, times: u32, t: u8, s: &[u8], ids: &[u8]) -> Out {
        let (a, b) = (scalar(&s[..32])?, scalar(&s[32..])?);
        let mut two = [a, b];
        let mut rng = Same(s);
        for _ in 0..times {
            let r = match op {
                0 => Scalar::random(&mut rng),
                1 => pq_share::deal(&two[0], t, ids, &mut rng).map_err(code)?[&ids[1]],
                2 => pq_share::reshare_part(ids[0], &two[0], &ids[..2], t, ids, &mut rng).map_err(code)?[&ids[1]],
                3 => pq_share::interpolate(&[(ids[0], two[0]), (ids[1], b)]).map_err(code)?,
                _ => pq_share::sum(&two),
            };
            two[0] = std::hint::black_box(r);
        }
        Ok(bytes(&two[0]).to_vec())
    }

    /// The answer when the generator did not run dry.
    fn with<T>(random: &[u8], f: impl FnOnce(&mut Given) -> Result<T, i64>) -> (Result<T, i64>, u64) {
        let mut rng = Given::new(random);
        let r = f(&mut rng);
        (if rng.dry { Err(NO_RANDOM) } else { r }, rng.at as u64)
    }

    pub fn public(b: &[u8]) -> Out {
        dec(b).map(|p| enc(&p))
    }

    pub fn public_of_secret(s: &[u8]) -> Out {
        let s = scalar(s)?;
        let nz = Option::<p256::NonZeroScalar>::from(p256::NonZeroScalar::new(s)).ok_or(BAD_POINT)?;
        Ok(enc(&PublicKey::from_secret_scalar(&nz)))
    }

    pub fn random_scalar(random: &[u8]) -> (Out, u64) {
        with(random, |rng| Ok(bytes(&Scalar::random(rng)).to_vec()))
    }

    pub fn seal(to: &[u8], aad: &[u8], plain: &[u8], random: &[u8]) -> (Out, u64) {
        let to = match dec(to) {
            Ok(p) => p,
            Err(c) => return (Err(c), 0),
        };
        with(random, |rng| seal::seal(&to, plain, aad, rng).map_err(code))
    }

    pub fn ephemeral(sealed: &[u8]) -> Out {
        seal::ephemeral_of(sealed).map(|p| enc(&p)).map_err(code)
    }

    pub fn open_shared(shared: &[u8], to: &[u8], aad: &[u8], sealed: &[u8]) -> Out {
        let (shared, to) = (dec(shared)?, dec(to)?);
        seal::open_with_shared(&shared, &to, sealed, aad).map_err(code)
    }

    pub fn open_x(x: &[u8], to: &[u8], aad: &[u8], sealed: &[u8]) -> Out {
        let x: &[u8; 32] = x.try_into().map_err(|_| BAD_ARG)?;
        let to = dec(to)?;
        seal::open_with_x(x, &to, sealed, aad).map_err(code)
    }

    pub fn open_secret(secret: &[u8], aad: &[u8], sealed: &[u8]) -> Out {
        let s = scalar(secret)?;
        seal::open_with_secret(&s, sealed, aad).map_err(code)
    }

    struct HostKey(u64);

    impl DeviceKey for HostKey {
        fn ecdh(&self, peer: &PublicKey) -> vulti_core::Result<[u8; 32]> {
            let peer = peer.to_sec1_point(false);
            let mut x = [0u8; 32];
            if host::ecdh(self.0, peer.as_bytes(), &mut x) != 0 {
                return Err(Error::DeviceKey(String::new()));
            }
            Ok(x)
        }
    }

    pub const SHARE_AAD: &[u8] = b"vulti/share/v1";
    pub const DEVICE_PACKAGE_AAD: &[u8] = b"vulti/device-package/v1";

    /// share.rs `open_with_key` is private: its two public callers, which
    /// fix the aad (`which` 0: share.rs `open_with_device`, SHARE_AAD;
    /// 1: device.rs `open_on_own_device`, DEVICE_PACKAGE_AAD).
    pub fn open_device(ctx: u64, own: &[u8], which: u8, sealed: &[u8]) -> Out {
        let own = dec(own)?;
        if which == 0 {
            vulti_core::share::open_with_device(&HostKey(ctx), &own, sealed).map_err(code)
        } else {
            vulti_core::device::open_on_own_device(&HostKey(ctx), &own, sealed).map_err(code)
        }
    }

    fn put_shares(m: BTreeMap<u8, Scalar>) -> Vec<u8> {
        let mut out = Vec::with_capacity(33 * m.len());
        for (id, s) in m {
            out.push(id);
            out.extend_from_slice(&bytes(&s));
        }
        out
    }

    fn small(n: i64) -> Result<u8, i64> {
        u8::try_from(n).map_err(|_| BAD_ARG)
    }

    pub fn deal(k: &[u8], threshold: i64, members: &[u8], random: &[u8]) -> (Out, u64) {
        let pre = || Ok::<_, i64>((small(threshold)?, scalar(k)?));
        let (t, k) = match pre() {
            Ok(v) => v,
            Err(c) => return (Err(c), 0),
        };
        with(random, |rng| pq_share::deal(&k, t, members, rng).map(put_shares).map_err(code))
    }

    pub fn reshare_part(me: i64, k: &[u8], participants: &[u8], threshold: i64, members: &[u8], random: &[u8]) -> (Out, u64) {
        let pre = || Ok::<_, i64>((small(threshold)?, small(me)?, scalar(k)?));
        let (t, me, k) = match pre() {
            Ok(v) => v,
            Err(c) => return (Err(c), 0),
        };
        with(random, |rng| pq_share::reshare_part(me, &k, participants, t, members, rng).map(put_shares).map_err(code))
    }

    /// As blood/seal's `vs_poly` writes it: the constant, then for each
    /// query a byte (0 or the error) and the share.
    pub fn poly(mode: i64, me: i64, k: &[u8], participants: &[u8], threshold: i64, random: &[u8], queries: &[u8]) -> (Out, u64) {
        let pre = || {
            if mode != 0 && mode != 1 {
                return Err(BAD_ARG);
            }
            Ok::<_, i64>((small(threshold)?, small(me)?, scalar(k)?))
        };
        let (t, me, k) = match pre() {
            Ok(v) => v,
            Err(c) => return (Err(c), 0),
        };
        with(random, |rng| {
            let p = if mode == 0 {
                pq_share::Poly::new(k, t, rng)
            } else {
                pq_share::Poly::reshare(me, &k, participants, t, rng)
            }
            .map_err(code)?;
            let mut out = bytes(&p.constant()).to_vec();
            for &q in queries {
                match p.share_for(q) {
                    Ok(s) => {
                        out.push(0);
                        out.extend_from_slice(&bytes(&s));
                    }
                    Err(e) => {
                        out.push((-code(e)) as u8);
                        out.extend_from_slice(&[0; 32]);
                    }
                }
            }
            Ok(out)
        })
    }

    pub fn sum(parts: &[u8]) -> Out {
        if parts.len() % 32 != 0 || parts.len() > 32 * 255 {
            return Err(BAD_ARG);
        }
        let ps = parts.chunks(32).map(scalar).collect::<Result<Vec<_>, _>>()?;
        Ok(bytes(&pq_share::sum(&ps)).to_vec())
    }

    pub fn interpolate(shares: &[u8]) -> Out {
        if shares.len() % 33 != 0 || shares.len() > 33 * 300 {
            return Err(BAD_ARG);
        }
        let ss = shares.chunks(33).map(|c| Ok((c[0], scalar(&c[1..])?))).collect::<Result<Vec<_>, i64>>()?;
        pq_share::interpolate(&ss).map(|k| bytes(&k).to_vec()).map_err(code)
    }

    /// The x of `secret` × `peer`, as a device key answers: for the cases.
    pub fn ecdh_x(secret: &[u8], peer: &[u8]) -> Out {
        let (s, p) = (scalar(secret)?, dec(peer)?);
        let shared = PublicKey::from_affine((p.to_projective() * s).to_affine()).map_err(|_| BAD_POINT)?;
        Ok(enc(&shared)[1..].to_vec())
    }

    /// `secret` × `peer`, compressed: the shared point, for the cases.
    pub fn ecdh_point(secret: &[u8], peer: &[u8]) -> Out {
        let (s, p) = (scalar(secret)?, dec(peer)?);
        PublicKey::from_affine((p.to_projective() * s).to_affine()).map(|p| enc(&p)).map_err(|_| BAD_POINT)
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

    /// 0..=max, near enough to even for test lengths.
    pub fn upto(&mut self, max: u64) -> u64 {
        ((self.u64() as u128 * (max as u128 + 1)) >> 64) as u64
    }

    /// True once in `n`.
    pub fn one_in(&mut self, n: u64) -> bool {
        self.upto(n - 1) == 0
    }

    pub fn fill(&mut self, out: &mut [u8]) {
        for c in out.chunks_mut(8) {
            let w = self.u64().to_le_bytes();
            c.copy_from_slice(&w[..c.len()]);
        }
    }

    /// 0..=max bytes.
    pub fn some(&mut self, max: u64) -> Vec<u8> {
        let n = self.upto(max) as usize;
        self.bytes(n)
    }

    pub fn bytes(&mut self, n: usize) -> Vec<u8> {
        let mut v = vec![0u8; n];
        self.fill(&mut v);
        v
    }
}

pub fn unhex(s: &str) -> Vec<u8> {
    assert!(s.len() % 2 == 0);
    (0..s.len() / 2).map(|i| u8::from_str_radix(&s[2 * i..2 * i + 2], 16).unwrap()).collect()
}

/// n, the order of P-256, big-endian.
pub const ORDER: [u8; 32] = [
    0xff, 0xff, 0xff, 0xff, 0x00, 0x00, 0x00, 0x00, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xbc, 0xe6, 0xfa,
    0xad, 0xa7, 0x17, 0x9e, 0x84, 0xf3, 0xb9, 0xca, 0xc2, 0xfc, 0x63, 0x25, 0x51,
];

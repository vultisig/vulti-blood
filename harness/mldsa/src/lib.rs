//! EXPERIMENT (reports/crypto/mldsa.md). Two sides of the same operations:
//! [`blood`], the functions blood/mldsa exports, and [`rust`], libcrux-ml-dsa
//! as Vulti's core calls it (pq_identity.rs), plus [`plain`], the arithmetic
//! of FIPS 204 written with `%` and `/` for the field comparison.
//!
//! Nothing here prints a key, a seed or a message: a failing case is named
//! by its seed and number, which replay it.

pub const Q: i64 = 8_380_417;

/// Result codes of the Blood functions (seam.blood).
pub const OK: i32 = 1;
pub const LENGTH: i32 = -1;
pub const CONTEXT: i32 = -2;
pub const REJECTION: i32 = -3;
pub const MALFORMED_HINT: i32 = 2;
pub const Z_BOUND: i32 = 3;
pub const MISMATCH: i32 = 4;
/// Not a code of the library: the call trapped.
pub const TRAPPED: i32 = -999;

/// A parameter set, as both sides know it.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Params {
    pub k: usize,
    pub l: usize,
    pub pk_len: usize,
    pub sk_len: usize,
    pub sig_len: usize,
    pub eta: i32,
    pub tau: usize,
    pub gamma1_bits: usize,
    pub gamma2: i32,
    pub omega: usize,
    pub ctilde_len: usize,
}

pub const ML_DSA_44: Params = Params {
    k: 4, l: 4, pk_len: 1312, sk_len: 2560, sig_len: 2420, eta: 2, tau: 39, gamma1_bits: 17,
    gamma2: 95232, omega: 80, ctilde_len: 32,
};
pub const ML_DSA_65: Params = Params {
    k: 6, l: 5, pk_len: 1952, sk_len: 4032, sig_len: 3309, eta: 4, tau: 49, gamma1_bits: 19,
    gamma2: 261888, omega: 55, ctilde_len: 48,
};
pub const ML_DSA_87: Params = Params {
    k: 8, l: 7, pk_len: 2592, sk_len: 4896, sig_len: 4627, eta: 2, tau: 60, gamma1_bits: 19,
    gamma2: 261888, omega: 75, ctilde_len: 64,
};

impl Params {
    pub fn beta(&self) -> i32 {
        self.tau as i32 * self.eta
    }
    pub fn z_bits(&self) -> usize {
        self.gamma1_bits + 1
    }
    /// Offset of the hint in a signature.
    pub fn hint_at(&self) -> usize {
        self.ctilde_len + self.l * 32 * self.z_bits()
    }
    pub fn name(&self) -> &'static str {
        match self.k {
            4 => "ML-DSA-44",
            6 => "ML-DSA-65",
            _ => "ML-DSA-87",
        }
    }
}

/// The parameter set the linked Blood library was built for.
pub fn params() -> Params {
    let s = blood::sizes();
    let p = match s[0] {
        4 => ML_DSA_44,
        6 => ML_DSA_65,
        8 => ML_DSA_87,
        k => panic!("the Blood library reports K = {k}"),
    };
    assert_eq!(
        [p.k as u32, p.l as u32, p.pk_len as u32, p.sk_len as u32, p.sig_len as u32],
        s,
        "the Blood library's sizes are not those of {}",
        p.name()
    );
    p
}

pub mod blood {
    use super::TRAPPED;

    extern "C" {
        fn vd_sizes(o: *mut u8, ol: usize) -> i32;
        fn vd_keygen(s: *const u8, sl: usize, pk: *mut u8, pkl: usize, sk: *mut u8, skl: usize) -> i32;
        fn vd_sign(
            sk: *const u8, skl: usize, m: *const u8, ml: usize, c: *const u8, cl: usize,
            r: *const u8, rl: usize, sig: *mut u8, sigl: usize,
        ) -> i32;
        fn vd_sign_internal(
            sk: *const u8, skl: usize, m: *const u8, ml: usize, r: *const u8, rl: usize,
            sig: *mut u8, sigl: usize,
        ) -> i32;
        fn vd_verify(
            pk: *const u8, pkl: usize, m: *const u8, ml: usize, c: *const u8, cl: usize,
            sig: *const u8, sigl: usize,
        ) -> i32;
        fn vd_verify_internal(
            pk: *const u8, pkl: usize, m: *const u8, ml: usize, sig: *const u8, sigl: usize,
        ) -> i32;
        fn vd_field(op: u32, a: i64, b: i64) -> i64;
        fn vd_ntt(inverse: u32, s: *const u8, sl: usize, d: *mut u8, dl: usize) -> i32;
        fn blood_last_trap_code() -> i32;
    }

    /// The code of the call that just returned on this thread, or TRAPPED.
    fn checked(r: i32) -> i32 {
        if unsafe { blood_last_trap_code() } != 0 { TRAPPED } else { r }
    }

    /// K, L, PK_LEN, SK_LEN, SIG_LEN.
    pub fn sizes() -> [u32; 5] {
        let mut b = [0u8; 20];
        assert_eq!(checked(unsafe { vd_sizes(b.as_mut_ptr(), 20) }), 1);
        std::array::from_fn(|i| u32::from_le_bytes(b[4 * i..4 * i + 4].try_into().unwrap()))
    }

    pub fn keygen(seed: &[u8], pk: &mut [u8], sk: &mut [u8]) -> i32 {
        checked(unsafe {
            vd_keygen(seed.as_ptr(), seed.len(), pk.as_mut_ptr(), pk.len(), sk.as_mut_ptr(), sk.len())
        })
    }

    pub fn sign(sk: &[u8], msg: &[u8], ctx: &[u8], rnd: &[u8], sig: &mut [u8]) -> i32 {
        checked(unsafe {
            vd_sign(
                sk.as_ptr(), sk.len(), msg.as_ptr(), msg.len(), ctx.as_ptr(), ctx.len(),
                rnd.as_ptr(), rnd.len(), sig.as_mut_ptr(), sig.len(),
            )
        })
    }

    pub fn sign_internal(sk: &[u8], mprime: &[u8], rnd: &[u8], sig: &mut [u8]) -> i32 {
        checked(unsafe {
            vd_sign_internal(
                sk.as_ptr(), sk.len(), mprime.as_ptr(), mprime.len(), rnd.as_ptr(), rnd.len(),
                sig.as_mut_ptr(), sig.len(),
            )
        })
    }

    pub fn verify(pk: &[u8], msg: &[u8], ctx: &[u8], sig: &[u8]) -> i32 {
        checked(unsafe {
            vd_verify(
                pk.as_ptr(), pk.len(), msg.as_ptr(), msg.len(), ctx.as_ptr(), ctx.len(),
                sig.as_ptr(), sig.len(),
            )
        })
    }

    pub fn verify_internal(pk: &[u8], mprime: &[u8], sig: &[u8]) -> i32 {
        checked(unsafe {
            vd_verify_internal(pk.as_ptr(), pk.len(), mprime.as_ptr(), mprime.len(), sig.as_ptr(), sig.len())
        })
    }

    /// One arithmetic function; None when the call trapped.
    pub fn field(op: u32, a: i64, b: i64) -> Option<i64> {
        let r = unsafe { vd_field(op, a, b) };
        if unsafe { blood_last_trap_code() } != 0 { None } else { Some(r) }
    }

    pub fn ntt(inverse: bool, a: &[i32; 256]) -> [i32; 256] {
        let mut src = [0u8; 1024];
        let mut dst = [0u8; 1024];
        for i in 0..256 {
            src[4 * i..4 * i + 4].copy_from_slice(&a[i].to_le_bytes());
        }
        let r = checked(unsafe { vd_ntt(inverse as u32, src.as_ptr(), 1024, dst.as_mut_ptr(), 1024) });
        assert_eq!(r, 1, "vd_ntt");
        std::array::from_fn(|i| i32::from_le_bytes(dst[4 * i..4 * i + 4].try_into().unwrap()))
    }
}

/// libcrux-ml-dsa, the multiplexed entry points Vulti's core calls
/// (`ml_dsa_65::generate_key_pair`, `sign`, `verify`), with the result of
/// verification as the same codes the Blood side gives.
pub mod rust {
    use super::{Params, CONTEXT, MALFORMED_HINT, MISMATCH, OK, REJECTION, Z_BOUND};
    use libcrux_ml_dsa::{SigningError, VerificationError};

    fn sign_code(e: SigningError) -> i32 {
        match e {
            SigningError::RejectionSamplingError => REJECTION,
            SigningError::ContextTooLongError => CONTEXT,
        }
    }

    fn verify_code(r: Result<(), VerificationError>) -> i32 {
        match r {
            Ok(()) => OK,
            Err(VerificationError::MalformedHintError) => MALFORMED_HINT,
            Err(VerificationError::SignerResponseExceedsBoundError) => Z_BOUND,
            Err(VerificationError::CommitmentHashesDontMatchError) => MISMATCH,
            Err(VerificationError::VerificationContextTooLongError) => CONTEXT,
        }
    }

    macro_rules! set {
        ($m:ident, $vk:ident, $sk:ident, $sig:ident) => {
            pub mod $m {
                use super::*;
                use libcrux_ml_dsa::$m::{self as lib, $sig, $sk, $vk};

                pub fn keygen(seed: [u8; 32], pk: &mut [u8], sk: &mut [u8]) {
                    let pair = lib::generate_key_pair(seed);
                    pk.copy_from_slice(pair.verification_key.as_ref());
                    sk.copy_from_slice(pair.signing_key.as_ref());
                }
                pub fn sign(sk: &[u8], msg: &[u8], ctx: &[u8], rnd: [u8; 32], sig: &mut [u8]) -> i32 {
                    match lib::sign(&$sk::new(sk.try_into().unwrap()), msg, ctx, rnd) {
                        Ok(s) => {
                            sig.copy_from_slice(s.as_ref());
                            OK
                        }
                        Err(e) => sign_code(e),
                    }
                }
                pub fn sign_internal(sk: &[u8], mprime: &[u8], rnd: [u8; 32], sig: &mut [u8]) -> i32 {
                    match lib::sign_internal(&$sk::new(sk.try_into().unwrap()), mprime, rnd) {
                        Ok(s) => {
                            sig.copy_from_slice(s.as_ref());
                            OK
                        }
                        Err(e) => sign_code(e),
                    }
                }
                pub fn verify(pk: &[u8], msg: &[u8], ctx: &[u8], sig: &[u8]) -> i32 {
                    verify_code(lib::verify(
                        &$vk::new(pk.try_into().unwrap()),
                        msg,
                        ctx,
                        &$sig::new(sig.try_into().unwrap()),
                    ))
                }
                pub fn verify_internal(pk: &[u8], mprime: &[u8], sig: &[u8]) -> i32 {
                    verify_code(lib::verify_internal(
                        &$vk::new(pk.try_into().unwrap()),
                        mprime,
                        &$sig::new(sig.try_into().unwrap()),
                    ))
                }
            }
        };
    }
    set!(ml_dsa_44, MLDSA44VerificationKey, MLDSA44SigningKey, MLDSA44Signature);
    set!(ml_dsa_65, MLDSA65VerificationKey, MLDSA65SigningKey, MLDSA65Signature);
    set!(ml_dsa_87, MLDSA87VerificationKey, MLDSA87SigningKey, MLDSA87Signature);

    macro_rules! pick {
        ($p:expr, $f:ident ( $($a:expr),* )) => {
            match $p.k {
                4 => ml_dsa_44::$f($($a),*),
                6 => ml_dsa_65::$f($($a),*),
                _ => ml_dsa_87::$f($($a),*),
            }
        };
    }

    pub fn keygen(p: &Params, seed: [u8; 32], pk: &mut [u8], sk: &mut [u8]) {
        pick!(p, keygen(seed, pk, sk))
    }
    pub fn sign(p: &Params, sk: &[u8], msg: &[u8], ctx: &[u8], rnd: [u8; 32], sig: &mut [u8]) -> i32 {
        pick!(p, sign(sk, msg, ctx, rnd, sig))
    }
    pub fn sign_internal(p: &Params, sk: &[u8], mprime: &[u8], rnd: [u8; 32], sig: &mut [u8]) -> i32 {
        pick!(p, sign_internal(sk, mprime, rnd, sig))
    }
    pub fn verify(p: &Params, pk: &[u8], msg: &[u8], ctx: &[u8], sig: &[u8]) -> i32 {
        pick!(p, verify(pk, msg, ctx, sig))
    }
    pub fn verify_internal(p: &Params, pk: &[u8], mprime: &[u8], sig: &[u8]) -> i32 {
        pick!(p, verify_internal(pk, mprime, sig))
    }
}

/// FIPS 204's arithmetic written the plain way, with `%` and `/` on wide
/// integers: what the Blood functions are compared with.
pub mod plain {
    use super::Q;

    pub fn md(a: i128) -> i64 {
        a.rem_euclid(Q as i128) as i64
    }

    /// r mod+- m: the representative in (-m/2, m/2] for even m.
    pub fn mod_pm(r: i64, m: i64) -> i64 {
        let x = r.rem_euclid(m);
        if x > m / 2 { x - m } else { x }
    }

    /// Algorithm 35, for r in [0, q): (r1, r0).
    pub fn power2round(r: i64) -> (i64, i64) {
        let r0 = mod_pm(r, 8192);
        ((r - r0) / 8192, r0)
    }

    /// Algorithm 36, for r in [0, q): (r1, r0).
    pub fn decompose(r: i64, gamma2: i64) -> (i64, i64) {
        let r0 = mod_pm(r, 2 * gamma2);
        if r - r0 == Q - 1 { (0, r0 - 1) } else { ((r - r0) / (2 * gamma2), r0) }
    }

    /// Algorithm 39, MakeHint(z, r).
    pub fn make_hint(z: i64, r: i64, gamma2: i64) -> i64 {
        let r1 = decompose(md(r as i128), gamma2).0;
        let v1 = decompose(md((r + z) as i128), gamma2).0;
        (r1 != v1) as i64
    }

    /// Algorithm 40, UseHint(h, r).
    pub fn use_hint(h: i64, r: i64, gamma2: i64) -> i64 {
        let m = (Q - 1) / (2 * gamma2);
        let (r1, r0) = decompose(r, gamma2);
        if h == 1 && r0 > 0 {
            (r1 + 1).rem_euclid(m)
        } else if h == 1 {
            (r1 - 1).rem_euclid(m)
        } else {
            r1
        }
    }

    /// x^e mod q.
    pub fn pow(mut x: i64, mut e: u64) -> i64 {
        let mut r = 1i64;
        x = x.rem_euclid(Q);
        while e > 0 {
            if e & 1 == 1 {
                r = r * x % Q;
            }
            x = x * x % Q;
            e >>= 1;
        }
        r
    }

    /// Algorithm 41 by its meaning: w^[i] = w(zeta^(2 * bitrev8(i) + 1)),
    /// zeta = 1753, evaluated by Horner's rule.
    pub fn ntt(w: &[i32; 256]) -> [i64; 256] {
        std::array::from_fn(|i| {
            let x = pow(1753, 2 * (i as u8).reverse_bits() as u64 + 1);
            w.iter().rev().fold(0i64, |acc, &c| (acc * x + c as i64).rem_euclid(Q))
        })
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

    /// lo..=hi.
    pub fn range(&mut self, lo: i64, hi: i64) -> i64 {
        lo + self.upto((hi - lo) as u64) as i64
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

    pub fn arr32(&mut self) -> [u8; 32] {
        let mut v = [0u8; 32];
        self.fill(&mut v);
        v
    }
}

/// The count of a test: `default` times VD_SCALE percent (default 100).
pub fn count(default: usize) -> usize {
    let pct: usize = std::env::var("VD_SCALE").map_or(100, |v| v.parse().expect("VD_SCALE"));
    (default * pct / 100).max(1)
}

pub fn unhex(s: &str) -> Vec<u8> {
    assert!(s.len() % 2 == 0);
    (0..s.len() / 2).map(|i| u8::from_str_radix(&s[2 * i..2 * i + 2], 16).unwrap()).collect()
}

pub fn hex(b: &[u8]) -> String {
    b.iter().map(|x| format!("{x:02x}")).collect()
}

/// SHA3-256 (libcrux-sha3), to name an output without printing it.
pub fn digest(b: &[u8]) -> String {
    hex(&libcrux_sha3::sha256(b))
}

/// Mismatches are counted to the end of a test, never printed as bytes.
#[derive(Default)]
pub struct Tally {
    pub checks: u64,
    pub mismatches: u64,
    pub first: Vec<String>,
}

impl Tally {
    pub fn same(&mut self, at: usize, field: &str, a: &[u8], b: &[u8]) {
        self.is(at, field, a == b)
    }
    pub fn is(&mut self, at: usize, field: &str, ok: bool) {
        self.checks += 1;
        if !ok {
            self.mismatches += 1;
            if self.first.len() < 12 {
                self.first.push(format!("case {at}: {field}"));
            }
        }
    }
    pub fn finish(self, name: &str, cases: usize) {
        println!("{name}: cases={cases} comparisons={} mismatches={}", self.checks, self.mismatches);
        assert!(self.mismatches == 0, "{name}: {} mismatches, first: {:#?}", self.mismatches, self.first);
    }
}

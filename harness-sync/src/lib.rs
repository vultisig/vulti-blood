//! EXPERIMENT (reports/crypto/sync.md). What the differential tests of
//! blood/sync stand on: [`blood`], the one function it exports; [`up`], what
//! that asks its host for; [`Vault`], a real vault of vulti-core with the
//! secrets the harness gave it; [`logs`], logs and what is sent between them;
//! [`Rng`], from which every case comes. Most of it is harness-vault's.
//!
//! Nothing here prints a key, a password or a plaintext: a failing case is
//! named by its seed and number, which replay it.

pub mod gen;
pub mod logs;
pub mod run;
pub mod sessions;
pub mod up;

use core::convert::Infallible;
use p256::elliptic_curve::PrimeField;
use rand_core::{TryCryptoRng, TryRng};
use std::collections::BTreeMap;
use vulti_core::sharing::{dkg_deal_on, dkg_finalize, KeyShare};
use vulti_core::sync::VaultLog;
use vulti_core::vault::{Entry, UnlockedVault, VaultPublic};
use vulti_core::{pq_share, Error};

pub const ROOM: i64 = -102;
/// The seam's own refusal of an argument: never a match.
pub const BAD_ARG: i64 = -101;
/// Not a code of the library: the call trapped.
pub const TRAPPED: i64 = -999;
/// Not a code of the library: an error of the Rust that has no code here.
pub const OTHER: i64 = -998;

pub fn code(e: &Error) -> i64 {
    match e {
        Error::Malformed => -111,
        Error::Decrypt => -112,
        Error::BadRetirement => -113,
        Error::NoSuchRecord => -114,
        Error::BadOtpauth => -116,
        Error::BadPoint => -121,
        Error::DeviceKey(_) => -141,
        _ => OTHER,
    }
}

/// What a call gives: 1 or 0 (Rust's `Some`/`None`, or a flag) or a code,
/// and what follows (after a code too: the log as it was left).
#[derive(Clone, PartialEq, Eq)]
pub struct Answer {
    pub code: i64,
    pub body: Vec<u8>,
}

pub fn yes(b: impl Into<Vec<u8>>) -> Answer {
    Answer { code: 1, body: b.into() }
}

pub fn flag(t: bool, b: impl Into<Vec<u8>>) -> Answer {
    Answer { code: t as i64, body: b.into() }
}

/// `Some` and its bytes, or `None`.
pub fn some(b: Option<Vec<u8>>) -> Answer {
    flag(b.is_some(), b.unwrap_or_default())
}

pub fn res(r: vulti_core::Result<Vec<u8>>) -> Answer {
    match r {
        Ok(b) => yes(b),
        Err(e) => Answer { code: code(&e), body: vec![] },
    }
}

/// A log after a call that changes it, and what the call gave.
pub fn with_log(log: &VaultLog, mended: bool, r: vulti_core::Result<Vec<u8>>) -> Answer {
    let mut a = res(r);
    let mut b = pieces([log_json(log)]);
    b.push(mended as u8);
    b.append(&mut a.body);
    Answer { code: a.code, body: b }
}

pub fn log_json(log: &VaultLog) -> Vec<u8> {
    serde_json::to_vec(log).unwrap()
}

/// The arguments of a call (seam.blood).
#[derive(Clone, Copy, Default)]
pub struct Call<'a> {
    pub op: i64,
    pub n: u64,
    pub mended: bool,
    pub s: &'a [u8],
    pub v: &'a [u8],
    pub log: &'a [u8],
    pub a: &'a [u8],
    pub b: &'a [u8],
    pub c: &'a [u8],
}

pub mod blood {
    use super::{Answer, Call, BAD_ARG, ROOM, TRAPPED};
    use std::cell::RefCell;

    extern "C" {
        fn vy_call(
            op: i64, n: u64, mended: i32, s: *const u8, sl: usize, v: *const u8, vl: usize, log: *const u8, ll: usize, a: *const u8,
            al: usize, b: *const u8, bl: usize, c: *const u8, cl: usize, o: *mut u8, ol: usize,
        ) -> i64;
        fn blood_last_trap_code() -> i32;
    }

    thread_local! {
        static ROOM_: RefCell<Vec<u8>> = RefCell::new(vec![0; 1 << 25]);
    }

    pub fn call(x: Call) -> Answer {
        ROOM_.with(|room| {
            let mut out = room.borrow_mut();
            let r = unsafe {
                vy_call(
                    x.op, x.n, x.mended as i32, x.s.as_ptr(), x.s.len(), x.v.as_ptr(), x.v.len(), x.log.as_ptr(), x.log.len(),
                    x.a.as_ptr(), x.a.len(), x.b.as_ptr(), x.b.len(), x.c.as_ptr(), x.c.len(), out.as_mut_ptr(), out.len(),
                )
            };
            if unsafe { blood_last_trap_code() } != 0 || r == 0 {
                return Answer { code: TRAPPED, body: vec![] };
            }
            if r == ROOM {
                return Answer { code: ROOM, body: vec![] };
            }
            let code = i64::from_be_bytes(out[..8].try_into().unwrap());
            assert_ne!(code, BAD_ARG, "operation {}: an argument the seam cannot read", x.op);
            let body = out[8..r as usize].to_vec();
            // For the search of memory in tests/short.rs.
            zeroize::Zeroize::zeroize(&mut out[..r as usize]);
            Answer { code, body }
        })
    }
}

/// Byte strings, each after its length (4 bytes, big-endian).
pub fn pieces<T: AsRef<[u8]>>(all: impl IntoIterator<Item = T>) -> Vec<u8> {
    let mut out = Vec::new();
    for p in all {
        let p = p.as_ref();
        out.extend((p.len() as u32).to_be_bytes());
        out.extend(p);
    }
    out
}

/// An entry as it crosses.
pub fn json(e: &Entry) -> Vec<u8> {
    serde_json::to_vec(e).unwrap()
}

pub fn entries(all: &[Entry]) -> Vec<u8> {
    pieces(all.iter().map(json))
}

pub fn scalar(b: [u8; 32]) -> p256::Scalar {
    Option::from(p256::Scalar::from_repr(b.into())).expect("a scalar below n")
}

// ------------------------------------------------------------- randomness

/// SplitMix64: a case's inputs and, for both sides, its random bytes.
#[derive(Clone)]
pub struct Rng(u64);

impl Rng {
    pub fn for_case(seed: u64, case: u64) -> Self {
        let mut r = Rng(seed ^ case.wrapping_mul(0x9e37_79b9_7f4a_7c15));
        r.next();
        r.next();
        r
    }

    /// From this state as it is (tests/pins.rs).
    pub fn raw(state: u64) -> Self {
        Rng(state)
    }

    pub fn next(&mut self) -> u64 {
        self.0 = self.0.wrapping_add(0x9e37_79b9_7f4a_7c15);
        let mut z = self.0;
        z = (z ^ (z >> 30)).wrapping_mul(0xbf58_476d_1ce4_e5b9);
        z = (z ^ (z >> 27)).wrapping_mul(0x94d0_49bb_1331_11eb);
        z ^ (z >> 31)
    }

    /// Below `n`.
    pub fn below(&mut self, n: u64) -> u64 {
        self.next() % n
    }

    pub fn one_in(&mut self, n: u64) -> bool {
        self.below(n) == 0
    }

    pub fn pick<'a, T>(&mut self, from: &'a [T]) -> &'a T {
        &from[self.below(from.len() as u64) as usize]
    }

    pub fn bytes(&mut self, n: usize) -> Vec<u8> {
        let mut out = vec![0; n];
        self.fill(&mut out);
        out
    }

    pub fn fill(&mut self, out: &mut [u8]) {
        for c in out.chunks_mut(8) {
            let b = self.next().to_le_bytes();
            c.copy_from_slice(&b[..c.len()]);
        }
    }
}

impl TryRng for Rng {
    type Error = Infallible;
    fn try_next_u32(&mut self) -> Result<u32, Infallible> {
        Ok(self.next() as u32)
    }
    fn try_next_u64(&mut self) -> Result<u64, Infallible> {
        Ok(self.next())
    }
    fn try_fill_bytes(&mut self, dst: &mut [u8]) -> Result<(), Infallible> {
        self.fill(dst);
        Ok(())
    }
}

impl TryCryptoRng for Rng {}

// --------------------------------------------------------------- the vault

/// A real vault and its session, with what the harness knows of it because
/// it gave the random bytes: `VaultPublic::create` draws `m` as the first 32
/// bytes of its generator.
pub struct Vault {
    pub group: p384::PublicKey,
    pub public: VaultPublic,
    pub session: UnlockedVault,
    pub m: [u8; 32],
    pub k: [u8; 32],
    pub keys: up::Keys,
}

/// Three devices' shares, each with its `k_j`, and `k`.
pub struct Setup {
    pub shares: Vec<KeyShare>,
    pub k: p256::Scalar,
}

impl Setup {
    pub fn new(rng: &mut Rng) -> Self {
        let ids = [1u8, 2, 3];
        let dealt: Vec<_> = ids.iter().map(|&m| dkg_deal_on::<p384::NistP384>(m, 2, b"vy", rng).unwrap()).collect();
        let dealings: Vec<_> = dealt.iter().map(|(_, d)| d.clone()).collect();
        let mut k = rng.bytes(32);
        k[0] &= 0x7f;
        let k = scalar(k.try_into().unwrap());
        let ks = pq_share::deal(&k, 2, &ids, rng).unwrap();
        let shares = ids
            .iter()
            .map(|&me| {
                let mine: BTreeMap<u8, p384::Scalar> =
                    dealt.iter().zip(ids).map(|((s, _), d)| (d, s.share_for(me).unwrap())).collect();
                dkg_finalize(me, 2, &ids, b"vy", &dealings, &mine).unwrap().with_pq(ks[&me])
            })
            .collect();
        Setup { shares, k }
    }

    pub fn group(&self) -> p384::PublicKey {
        self.shares[0].public.group_public
    }
}

impl Vault {
    pub fn create(group: p384::PublicKey, k: &p256::Scalar, rng: &mut Rng) -> Self {
        let mut m = [0; 32];
        rng.clone().fill(&mut m);
        let (public, session) = VaultPublic::create(&group, k, rng).unwrap();
        Self::of(group, public, session, m, (*k).to_repr().into())
    }

    fn of(group: p384::PublicKey, public: VaultPublic, session: UnlockedVault, m: [u8; 32], k: [u8; 32]) -> Self {
        let keys = up::Keys::of(&m);
        assert!(hex::decode(&public.entry3).unwrap() == keys.entry().to_bytes(), "the transcribed keys are not the vault's");
        Vault { group, public, session, m, k, keys }
    }

    /// This vault's decoy vault.
    pub fn decoy(&self, rng: &mut Rng) -> Self {
        let public = self.session.create_decoy(&self.group, rng).unwrap();
        let session = self.session.open_decoy(&public).unwrap();
        Self::of(self.group, public, session, up::decoy(&self.m), self.k)
    }

    /// The session, as the Blood side is given it.
    pub fn secret(&self) -> Vec<u8> {
        [self.m, self.k].concat()
    }

    pub fn json(&self) -> Vec<u8> {
        serde_json::to_vec(&self.public).unwrap()
    }

    /// Sealed to this vault's entry key: for records nothing would write.
    pub fn forge(&self, plaintext: &[u8], aad: &[u8], rng: &mut Rng) -> Vec<u8> {
        vulti_core::seal3::seal(&self.keys.entry(), plaintext, aad, rng).unwrap()
    }

    /// `UnlockedVault::seal_authored`, which is private to the core.
    pub fn seal_authored(&self, body: &str, aad: &[u8], rng: &mut Rng) -> Vec<u8> {
        let record = serde_json::json!({ "body": body, "auth": hex::encode(self.tag(body.as_bytes())) });
        self.forge(&serde_json::to_vec(&record).unwrap(), aad, rng)
    }

    /// vault.rs's `tag`.
    pub fn tag(&self, body: &[u8]) -> Vec<u8> {
        use hmac::{KeyInit, Mac};
        let mut mac = hmac::Hmac::<sha2::Sha256>::new_from_slice(&self.keys.author()).unwrap();
        mac.update(body);
        mac.finalize().into_bytes().to_vec()
    }
}


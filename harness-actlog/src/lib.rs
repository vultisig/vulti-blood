//! EXPERIMENT (reports/crypto/actlog.md). What the differential tests of
//! blood/actlog stand on: [`blood`], the one function it exports; [`Vault`],
//! a real vault of vulti-core whose keys the harness can derive too, for the
//! steps the Blood port leaves to its caller; [`Rng`], from which every case
//! comes.
//!
//! Nothing here prints a key, a password or a plaintext: a failing case is
//! named by its seed and number, which replay it.

pub mod gen;
pub mod run;

use core::convert::Infallible;
use rand_core::{TryCryptoRng, TryRng};
use vulti_core::activity::{Event, Login};
use vulti_core::seal3::{self, HybridPublic, HybridSecret};
use vulti_core::vault::{Entry, UnlockedVault, VaultPublic};
use vulti_core::Error;

pub const BAD_ARG: i64 = -101;
pub const TOO_SMALL: i64 = -102;
pub const MALFORMED: i64 = -111;
pub const DECRYPT: i64 = -112;
pub const NOT_BACKUP: i64 = -113;
pub const BACKUP_VERSION: i64 = -114;
pub const OTHER_VAULT: i64 = -115;
/// Not a code of the library: the call trapped.
pub const TRAPPED: i64 = -999;
/// Not a code of the library: an error of the Rust that has no code here.
pub const OTHER: i64 = -998;

pub fn code(e: &Error) -> i64 {
    match e {
        Error::Malformed => MALFORMED,
        Error::Decrypt => DECRYPT,
        Error::NotBackup => NOT_BACKUP,
        Error::BackupVersion => BACKUP_VERSION,
        Error::OtherVault => OTHER_VAULT,
        _ => OTHER,
    }
}

// ---------------------------------------------------------------- the seam

/// The Public Suffix List for the Blood side: `psl::domain_str`.
///
/// # Safety
/// Called by the Blood library with its own buffers.
#[no_mangle]
pub unsafe extern "C" fn va_host_psl_domain(name: *const u8, nl: usize, out: *mut u8, ol: usize) -> i64 {
    let name = if nl == 0 { &[][..] } else { std::slice::from_raw_parts(name, nl) };
    let Ok(name) = std::str::from_utf8(name) else { return -1 };
    match psl::domain_str(name) {
        Some(d) if d.len() <= ol => {
            std::ptr::copy_nonoverlapping(d.as_ptr(), out, d.len());
            d.len() as i64
        }
        _ => -1,
    }
}

/// What a call gives: its tag (Rust's `Some`/`None`, or a flag) and what
/// follows; or a code.
pub type Answer = Result<(bool, Vec<u8>), i64>;

pub mod blood {
    use super::{Answer, TOO_SMALL, TRAPPED};
    use std::cell::RefCell;

    extern "C" {
        fn va_call(
            op: i64, n1: u64, n2: u64, a: *const u8, al: usize, b: *const u8, bl: usize, c: *const u8, cl: usize,
            d: *const u8, dl: usize, o: *mut u8, ol: usize,
        ) -> i64;
        #[cfg(feature = "bench")]
        fn va_again(
            op: i64, times: u64, n1: u64, n2: u64, a: *const u8, al: usize, b: *const u8, bl: usize, c: *const u8, cl: usize,
            d: *const u8, dl: usize,
        ) -> i64;
        fn blood_last_trap_code() -> i32;
    }

    /// The operation `times` times on inputs read once (bench/bench.blood).
    #[cfg(feature = "bench")]
    pub fn again(op: i64, times: u64, (n1, n2): (u64, u64), [a, b, c, d]: [&[u8]; 4]) -> i64 {
        let r = unsafe {
            va_again(op, times, n1, n2, a.as_ptr(), a.len(), b.as_ptr(), b.len(), c.as_ptr(), c.len(), d.as_ptr(), d.len())
        };
        assert!(unsafe { blood_last_trap_code() } == 0 && r > 0, "{op}: {r}");
        r
    }

    thread_local! {
        static ROOM: RefCell<Vec<u8>> = RefCell::new(vec![0; 1 << 16]);
    }

    /// One call (seam.blood, `va_call`), with as much room as it needs.
    pub fn call(op: i64, n1: u64, n2: u64, a: &[u8], b: &[u8], c: &[u8], d: &[u8]) -> Answer {
        ROOM.with(|room| {
            let mut out = room.borrow_mut();
            loop {
                let r = unsafe {
                    va_call(
                        op, n1, n2, a.as_ptr(), a.len(), b.as_ptr(), b.len(), c.as_ptr(), c.len(), d.as_ptr(), d.len(),
                        out.as_mut_ptr(), out.len(),
                    )
                };
                if unsafe { blood_last_trap_code() } != 0 || r == 0 {
                    return Err(TRAPPED);
                }
                if r == TOO_SMALL && out.len() < 1 << 29 {
                    let n = out.len() * 8;
                    out.resize(n, 0);
                    continue;
                }
                if r < 0 {
                    return Err(r);
                }
                return Ok((out[0] == 1, out[1..r as usize].to_vec()));
            }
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

pub fn logins(all: &[Login]) -> Vec<u8> {
    pieces(all.iter().flat_map(|(s, u, p)| [s, u, p]))
}

/// Events as they cross: activity.rs's own rows (its `Event::row`, private),
/// nothing clipped.
pub fn rows(all: &[Event]) -> Vec<u8> {
    let rows: Vec<_> = all
        .iter()
        .map(|e| (&e.id, e.at, e.device, &e.kind, &e.site, &e.name, e.count, e.in_decoy as u8))
        .collect();
    serde_json::to_vec(&rows).unwrap()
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

/// A real vault and its session, with the keys vault.rs keeps private:
/// `VaultPublic::create` draws the vault's secret m as the first 32 bytes of
/// its generator, and what comes of m is TRANSCRIBED here from vault3.rs
/// (with the crates it uses). `Vault::new` checks the entry key against the
/// vault's own; the author key is checked by every test that uses it, since
/// Rust's answers come out of the real one.
pub struct Vault {
    pub group: p384::PublicKey,
    pub public: VaultPublic,
    pub session: UnlockedVault,
    pub author: [u8; 32],
    pub entry: HybridSecret,
    pub to: HybridPublic,
    m: [u8; 32],
}

fn hkdf(m: &[u8; 32], label: &[u8], out: &mut [u8]) {
    hkdf::Hkdf::<sha2::Sha256>::new(None, m).expand(label, out).unwrap();
}

/// The entry key and the author key of m.
fn keys(m: &[u8; 32]) -> (HybridSecret, [u8; 32]) {
    use p384::elliptic_curve::ops::Reduce;
    use sha2::Digest;
    let dst = b"vulti/entry-key/v3";
    let h: [u8; 48] = sha2::Sha384::new()
        .chain_update((dst.len() as u32).to_be_bytes())
        .chain_update(dst)
        .chain_update(32u32.to_be_bytes())
        .chain_update(m)
        .finalize()
        .into();
    let s = <p384::Scalar as Reduce<p384::FieldBytes>>::reduce(&h.into());
    let mut seed = [0; 64];
    hkdf(m, b"vulti/entry-kem/v3", &mut seed);
    let mut author = [0; 32];
    hkdf(m, b"vulti/author-key/v3", &mut author);
    (HybridSecret::from_parts(s.to_bytes().into(), seed).unwrap(), author)
}

impl Vault {
    pub fn new(rng: &mut Rng) -> Self {
        use p384::elliptic_curve::Generate;
        let group = p384::PublicKey::from_secret_scalar(&p384::NonZeroScalar::generate_from_rng(rng));
        let k = p256::Scalar::from(rng.next());
        Self::create(group, &k, rng)
    }

    pub fn create(group: p384::PublicKey, k: &p256::Scalar, rng: &mut Rng) -> Self {
        let mut m = [0; 32];
        rng.clone().fill(&mut m);
        let (public, session) = VaultPublic::create(&group, k, rng).unwrap();
        Self::of(group, public, session, m)
    }

    fn of(group: p384::PublicKey, public: VaultPublic, session: UnlockedVault, m: [u8; 32]) -> Self {
        let (entry, author) = keys(&m);
        let to = HybridPublic::from_bytes(&hex::decode(&public.entry3).unwrap()).unwrap();
        assert!(to == entry.public(), "the transcribed entry key is not the vault's");
        Vault { group, public, session, author, entry, to, m }
    }

    /// This vault's decoy vault.
    pub fn decoy(&self, rng: &mut Rng) -> Self {
        let public = self.session.create_decoy(&self.group, rng).unwrap();
        let session = self.session.open_decoy(&public).unwrap();
        let mut m = [0; 32];
        hkdf(&self.m, b"vulti/decoy/v3", &mut m);
        Self::of(self.group, public, session, m)
    }

    /// vault.rs's `derived_key`.
    pub fn derived_key(&self, label: &[u8]) -> [u8; 32] {
        use sha2::Digest;
        sha2::Sha256::new().chain_update(label).chain_update(self.author).finalize().into()
    }

    /// vault.rs's `open_sealed`.
    pub fn open_sealed(&self, sealed: &[u8], aad: &[u8]) -> Result<Vec<u8>, Error> {
        seal3::open(&self.entry, sealed, aad)
    }
}

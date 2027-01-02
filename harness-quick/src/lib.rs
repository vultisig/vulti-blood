//! EXPERIMENT (reports/crypto/quick.md). Two sides of the same calls:
//! [`blood`], what blood/quick exports, and [`rust`], vulti-core's quick.rs
//! itself (worktrees/align-core), driven the same way: same inputs, same
//! random bytes, the result in the same bytes.
//!
//! Nothing here prints a key, a password or a plaintext: a failing case is
//! named by its seed and number, which replay it.

use std::cell::RefCell;
use vulti_core::quick::{DeviceKey, SoftwareDeviceKey};
use vulti_core::Error;

pub const BAD_ARG: i64 = -101;
pub const TOO_SMALL: i64 = -102;
pub const MALFORMED: i64 = -111;
pub const DECRYPT: i64 = -112;
pub const BAD_POINT: i64 = -121;
pub const BAD_HOST: i64 = -131;
pub const BAD_PASSKEY: i64 = -132;
pub const DEVICE_KEY: i64 = -133;
pub const RANDOM: i64 = -134;
/// Not a code of the library: the call trapped.
pub const TRAPPED: i64 = -999;
/// Not a code of the library: an error of the Rust that has no code here.
pub const OTHER: i64 = -998;

pub const GET: i64 = 1;
pub const FIND: i64 = 2;
pub const FIND_WITH_FILES: i64 = 3;
pub const PUT: i64 = 4;
pub const UPSERT: i64 = 5;
pub const UPSERT_EDIT: i64 = 6;
pub const PASSKEYS: i64 = 7;
pub const ADD_DECOYS: i64 = 8;
pub const STORE: i64 = 9;
pub const REBUILD_RANKED: i64 = 10;
pub const KEY_OPERATIONS: i64 = 11;
pub const FIND_IN_ENTRIES_RANKED: i64 = 12;
pub const SHARED_ITEM: i64 = 13;
pub const NORMALIZE_HOST: i64 = 14;
pub const RELEASED_SITE: i64 = 15;
pub const REBUILD: i64 = 16;
pub const FIND_IN_ENTRIES: i64 = 17;
/// These two against the released 26.9 alone (tests/released.rs).
pub const CODE_FOR: i64 = 18;
pub const CODE_SITE: i64 = 19;

/// What a call gives: how many random bytes it took and its bytes, or a code.
pub type Answer = Result<(u64, Vec<u8>), i64>;

/// The device key of a call: a software key's bytes (32 zero bytes: the
/// scalar zero), or the platform's ([`platform`]).
#[derive(Clone, Copy)]
pub enum Dev<'a> {
    Soft(&'a [u8; 32]),
    Platform,
}

// ------------------------------------------------- the platform's device key

/// A device key outside both libraries, as a platform's is: it counts its
/// operations and can refuse one.
pub struct Platform {
    key: SoftwareDeviceKey,
    pub calls: usize,
    /// The operation (counted from 1) that fails with `DeviceKey`.
    pub fail_at: usize,
}

thread_local! {
    static PLATFORM: RefCell<Option<Platform>> = const { RefCell::new(None) };
}

/// Sets this thread's platform key; its count starts at 0.
pub fn platform(key: &[u8; 32], fail_at: usize) {
    let key = SoftwareDeviceKey::from_bytes(*key).expect("a key");
    PLATFORM.with(|p| *p.borrow_mut() = Some(Platform { key, calls: 0, fail_at }));
}

/// How many operations this thread's platform key was asked for.
pub fn platform_calls() -> usize {
    PLATFORM.with(|p| p.borrow().as_ref().map_or(0, |p| p.calls))
}

fn platform_ecdh(peer: &p256::PublicKey) -> Result<[u8; 32], Error> {
    PLATFORM.with(|p| {
        let mut p = p.borrow_mut();
        let p = p.as_mut().expect("platform() first");
        p.calls += 1;
        if p.calls == p.fail_at {
            return Err(Error::DeviceKey("refused".into()));
        }
        p.key.ecdh(peer)
    })
}

/// Rust's side of the platform key.
pub struct PlatformKey;

impl DeviceKey for PlatformKey {
    fn ecdh(&self, peer: &p256::PublicKey) -> Result<[u8; 32], Error> {
        platform_ecdh(peer)
    }
}

/// Blood's side of the platform key (blood/quick/seam.blood, `Host`).
///
/// # Safety
/// Called by the Blood library with its own buffers.
#[no_mangle]
pub unsafe extern "C" fn vq_host_device_ecdh(peer: *const u8, pl: usize, out: *mut u8, ol: usize) -> i64 {
    let peer = std::slice::from_raw_parts(peer, pl);
    let Ok(peer) = p256::PublicKey::from_sec1_bytes(peer) else { return BAD_POINT };
    if ol < 32 {
        return TOO_SMALL;
    }
    match platform_ecdh(&peer) {
        Ok(z) => {
            std::ptr::copy_nonoverlapping(z.as_ptr(), out, 32);
            32
        }
        Err(e) => code(&e),
    }
}

thread_local! {
    /// How often the Blood side asked the list.
    pub static PSL_CALLS: RefCell<u64> = const { RefCell::new(0) };
}

/// The Public Suffix List for the Blood side: `psl::domain_str`.
///
/// # Safety
/// Called by the Blood library with its own buffers.
#[no_mangle]
pub unsafe extern "C" fn vq_host_psl_domain(name: *const u8, nl: usize, out: *mut u8, ol: usize) -> i64 {
    PSL_CALLS.with(|c| *c.borrow_mut() += 1);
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

pub fn code(e: &Error) -> i64 {
    match e {
        Error::Malformed => MALFORMED,
        Error::Decrypt => DECRYPT,
        Error::BadPoint => BAD_POINT,
        Error::BadHost => BAD_HOST,
        Error::BadPasskey => BAD_PASSKEY,
        Error::DeviceKey(_) => DEVICE_KEY,
        _ => OTHER,
    }
}

// ------------------------------------------------------------------ Blood

pub mod blood {
    use super::{Answer, Dev, TOO_SMALL, TRAPPED};

    extern "C" {
        fn vq_key_generate(r: *const u8, rl: usize, o: *mut u8, ol: usize) -> i64;
        fn vq_key(what: i64, b: *const u8, bl: usize, p: *const u8, pl: usize, o: *mut u8, ol: usize) -> i64;
        fn vq_blind_slot(
            d: *const u8, dl: usize, i: *const u8, il: usize, s: *const u8, sl: usize,
            t: *const u8, tl: usize, k: *const u8, kl: usize, bad: i64, o: *mut u8, ol: usize,
        ) -> i64;
        fn vq_call(
            op: i64, d: *const u8, dl: usize, s: *const u8, sl: usize, a: *const u8, al: usize,
            b: *const u8, bl: usize, c: *const u8, cl: usize, r: *const u8, rl: usize,
            o: *mut u8, ol: usize,
        ) -> i64;
        fn vq_char(what: i64, c: u32) -> i64;
        fn vq_text(what: i64, i: *const u8, il: usize, o: *mut u8, ol: usize) -> i64;
        fn blood_last_trap_code() -> i32;
    }

    fn checked(r: i64) -> i64 {
        if unsafe { blood_last_trap_code() } != 0 { TRAPPED } else { r }
    }

    pub fn last_trap() -> i32 {
        unsafe { blood_last_trap_code() }
    }

    fn bytes(r: i64, out: &[u8]) -> Result<Vec<u8>, i64> {
        if r > 0 { Ok(out[..r as usize].to_vec()) } else if r == 0 { Err(TRAPPED) } else { Err(r) }
    }

    /// `SoftwareDeviceKey::generate`: how many bytes it took, and the key.
    pub fn key_generate(random: &[u8]) -> Result<(u64, [u8; 32]), i64> {
        let mut out = [0u8; 40];
        let r = checked(unsafe { vq_key_generate(random.as_ptr(), random.len(), out.as_mut_ptr(), 40) });
        let b = bytes(r, &out)?;
        Ok((u64::from_le_bytes(b[..8].try_into().unwrap()), b[8..40].try_into().unwrap()))
    }

    /// 1 from_bytes and to_bytes, 2 the public key compressed, 3 uncompressed,
    /// 4 ECDH with `peer`.
    pub fn key(what: i64, key: &[u8], peer: &[u8]) -> Result<Vec<u8>, i64> {
        let mut out = [0u8; 80];
        let r = checked(unsafe {
            vq_key(what, key.as_ptr(), key.len(), peer.as_ptr(), peer.len(), out.as_mut_ptr(), 80)
        });
        bytes(r, &out)
    }

    /// `blind_slot`: the tag and the key.
    pub fn blind_slot(
        dev: Dev, input: &[u8], dst: &[u8], tag_info: &[u8], key_info: &[u8], bad: i64,
    ) -> Result<(String, [u8; 32]), i64> {
        let d: &[u8] = match dev { Dev::Soft(k) => &k[..], Dev::Platform => &[] };
        let mut out = [0u8; 96];
        let r = checked(unsafe {
            vq_blind_slot(
                d.as_ptr(), d.len(), input.as_ptr(), input.len(), dst.as_ptr(), dst.len(),
                tag_info.as_ptr(), tag_info.len(), key_info.as_ptr(), key_info.len(), bad,
                out.as_mut_ptr(), 96,
            )
        });
        let b = bytes(r, &out)?;
        Ok((String::from_utf8(b[..64].to_vec()).unwrap(), b[64..96].try_into().unwrap()))
    }

    /// One call of the module (seam.blood, `call`).
    pub fn call(op: i64, dev: Dev, store: &[u8], a: &[u8], b: &[u8], c: &[u8], random: &[u8]) -> Answer {
        let d: &[u8] = match dev { Dev::Soft(k) => &k[..], Dev::Platform => &[] };
        let mut room = 4096 + 2 * (store.len() + a.len() + b.len() + c.len());
        if let Dev::Platform = dev {
            // Never a second call: it would count the key's operations twice.
            room += 1 << 20;
        } else if matches!(op, super::REBUILD | super::REBUILD_RANKED) {
            // Nor for a rebuild, which is timed: every login gives slots, of
            // over 1,000 characters each. (1 << 18 alone was enough for 100
            // logins; a rebuild of 300 was made, and timed, twice.)
            room += (1 << 18) + 64 * a.len();
        }
        loop {
            let mut out = vec![0u8; room];
            let r = checked(unsafe {
                vq_call(
                    op, d.as_ptr(), d.len(), store.as_ptr(), store.len(), a.as_ptr(), a.len(),
                    b.as_ptr(), b.len(), c.as_ptr(), c.len(), random.as_ptr(), random.len(),
                    out.as_mut_ptr(), room,
                )
            });
            if r == TOO_SMALL && room < (1 << 28) {
                // The call is repeated whole. With a platform key the harness
                // gives enough room at once.
                room *= 8;
                continue;
            }
            let b = bytes(r, &out)?;
            return Ok((u64::from_le_bytes(b[..8].try_into().unwrap()), b[8..].to_vec()));
        }
    }

    /// 1 `is_alphanumeric`, 2 std's `is_whitespace`, 3 quick.sites's.
    pub fn char_is(what: i64, c: char) -> Result<bool, i64> {
        match checked(unsafe { vq_char(what, c as u32) }) {
            1 => Ok(true),
            2 => Ok(false),
            0 => Err(TRAPPED),
            r => Err(r),
        }
    }

    /// 1 `to_lowercase`, 2 `name_key`, 3 `trim`.
    pub fn text(what: i64, s: &str) -> Result<String, i64> {
        let mut out = vec![0u8; 3 * s.len() + 16];
        let r = checked(unsafe { vq_text(what, s.as_ptr(), s.len(), out.as_mut_ptr(), out.len()) });
        let b = bytes(r, &out)?;
        String::from_utf8(b[1..].to_vec()).map_err(|_| TRAPPED)
    }
}

// ------------------------------------------------------------------- Rust

pub mod rust {
    use super::*;
    use core::convert::Infallible;
    use p256::elliptic_curve::sec1::ToSec1Point;
    use rand_core::{TryCryptoRng, TryRng};
    use vulti_core::item::Item;
    use vulti_core::quick::{Found, QuickStore};
    use vulti_core::vault::{Credential, Entry};

    /// The caller's random bytes, taken in order.
    pub struct Stream<'a> {
        src: &'a [u8],
        pub at: usize,
        /// It ran out: the test gave too few bytes.
        pub short: bool,
    }

    impl<'a> Stream<'a> {
        pub fn of(src: &'a [u8]) -> Self {
            Self { src, at: 0, short: false }
        }
    }

    impl TryRng for Stream<'_> {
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
            if self.src.len() - self.at < dst.len() {
                self.short = true;
                dst.fill(0);
                return Ok(());
            }
            dst.copy_from_slice(&self.src[self.at..self.at + dst.len()]);
            self.at += dst.len();
            Ok(())
        }
    }

    impl TryCryptoRng for Stream<'_> {}

    pub fn key_generate(random: &[u8]) -> Result<(u64, [u8; 32]), i64> {
        let mut rng = Stream::of(random);
        let k = SoftwareDeviceKey::generate(&mut rng);
        if rng.short {
            return Err(RANDOM);
        }
        Ok((rng.at as u64, k.to_bytes()))
    }

    pub fn key(what: i64, key: &[u8], peer: &[u8]) -> Result<Vec<u8>, i64> {
        let bytes: [u8; 32] = key.try_into().map_err(|_| MALFORMED)?;
        let k = SoftwareDeviceKey::from_bytes(bytes).map_err(|e| code(&e))?;
        match what {
            1 => Ok(k.to_bytes().to_vec()),
            2 | 3 => {
                let p = k.public_key().map_err(|e| code(&e))?;
                Ok(p.to_sec1_point(what == 2).as_bytes().to_vec())
            }
            4 => {
                let peer = p256::PublicKey::from_sec1_bytes(peer).map_err(|_| BAD_POINT)?;
                Ok(k.ecdh(&peer).map_err(|e| code(&e))?.to_vec())
            }
            _ => Err(BAD_ARG),
        }
    }

    /// The software key of a call's bytes, as seam.blood's `raw_key`.
    pub fn raw_key(bytes: &[u8; 32]) -> Result<SoftwareDeviceKey, i64> {
        if bytes.iter().all(|b| *b == 0) {
            return Ok(SoftwareDeviceKey::generate(&mut Stream::of(&[0u8; 32])));
        }
        SoftwareDeviceKey::from_bytes(*bytes).map_err(|e| code(&e))
    }

    /// quick.rs's `blind_slot`, `blind_z` and `expand`, which are private:
    /// TRANSCRIBED here with the crates they use (not the module's code).
    /// The tests check it against the module through `get` and `put`.
    pub fn blind_slot(
        device: &dyn DeviceKey, input: &[u8], dst: &[u8], tag_info: &[u8], key_info: &[u8], bad: i64,
    ) -> Result<(String, [u8; 32]), i64> {
        use hkdf::Hkdf;
        use p256::hash2curve::GroupDigest;
        use sha2::Sha256;
        let point = p256::NistP256::hash_from_bytes(&[input], &[dst]).map_err(|_| bad)?;
        let peer = p256::PublicKey::from_affine(point.to_affine()).map_err(|_| BAD_POINT)?;
        let z = device.ecdh(&peer).map_err(|e| code(&e))?;
        let hk = Hkdf::<Sha256>::new(None, &z);
        let mut tag = [0u8; 32];
        let mut key = [0u8; 32];
        hk.expand(tag_info, &mut tag).map_err(|_| OTHER)?;
        hk.expand(key_info, &mut key).map_err(|_| OTHER)?;
        Ok((hex::encode(tag), key))
    }

    /// The slot of a host that is its own name's (`example.com`, a host
    /// already normalised with a site name): transcribed, as `blind_slot`.
    pub fn host_slot(device: &dyn DeviceKey, host: &str) -> (String, [u8; 32]) {
        use hkdf::Hkdf;
        use p256::hash2curve::GroupDigest;
        use sha2::Sha256;
        let name = host.split('.').next().unwrap();
        let input = format!("name:{name}");
        let point = p256::NistP256::hash_from_bytes(
            &[input.as_bytes()],
            &[b"vulti/quick/v1/P256_XMD:SHA-256_SSWU_RO_"],
        )
        .unwrap();
        let z = device.ecdh(&p256::PublicKey::from_affine(point.to_affine()).unwrap()).unwrap();
        let hk = Hkdf::<Sha256>::new(None, &z);
        let mut tag = [0u8; 32];
        let mut key = [0u8; 32];
        hk.expand(format!("vulti/quick/host-tag/v2:{host}").as_bytes(), &mut tag).unwrap();
        hk.expand(format!("vulti/quick/host-key/v2:{host}").as_bytes(), &mut key).unwrap();
        (hex::encode(tag), key)
    }

    /// A slot's blob for any plaintext: nonce, ciphertext, tag, as hex.
    pub fn seal(key: &[u8; 32], nonce: &[u8; 24], plain: &[u8]) -> String {
        use chacha20poly1305::aead::{Aead, KeyInit};
        use chacha20poly1305::{XChaCha20Poly1305, XNonce};
        let ct = XChaCha20Poly1305::new(key.into()).encrypt(XNonce::from_slice(nonce), plain).unwrap();
        hex::encode([nonce.as_slice(), &ct].concat())
    }

    fn text(b: &[u8]) -> Result<&str, i64> {
        std::str::from_utf8(b).map_err(|_| MALFORMED)
    }

    fn number(b: &[u8]) -> Result<usize, i64> {
        Ok(u64::from_le_bytes(b.try_into().map_err(|_| MALFORMED)?) as usize)
    }

    fn parts(b: &[u8]) -> Result<Vec<&[u8]>, i64> {
        let mut out = Vec::new();
        let mut at = 0;
        while at < b.len() {
            if b.len() - at < 4 {
                return Err(MALFORMED);
            }
            let n = u32::from_be_bytes(b[at..at + 4].try_into().unwrap()) as usize;
            at += 4;
            if b.len() - at < n {
                return Err(MALFORMED);
            }
            out.push(&b[at..at + n]);
            at += n;
        }
        Ok(out)
    }

    fn entries(b: &[u8]) -> Result<Vec<Entry>, i64> {
        parts(b)?.into_iter().map(|j| serde_json::from_slice(j).map_err(|_| MALFORMED)).collect()
    }

    fn texts(b: &[u8]) -> Result<Vec<String>, i64> {
        parts(b)?.into_iter().map(|t| text(t).map(str::to_owned)).collect()
    }

    fn j<T: serde::Serialize>(v: &T) -> String {
        serde_json::to_string(v).unwrap()
    }

    /// What was found, as seam.blood's `put_found` writes it.
    pub fn found_json(found: &[Found]) -> Vec<u8> {
        let rows: Vec<String> = found
            .iter()
            .map(|f| {
                format!(
                    "{{\"site\":{},\"username\":{},\"password\":{},\"totp\":{},\"file\":{},\"notes\":{},\"recent\":{},\"card\":{},\"item\":{},\"id\":{},\"file_ref\":{}}}",
                    j(&f.site), j(&f.username), j(&f.password), j(&f.totp), j(&f.file), j(&f.notes),
                    f.recent, j(&f.card), j(&f.item), j(&f.id), j(&f.file_ref),
                )
            })
            .collect();
        format!("[{}]", rows.join(",")).into_bytes()
    }

    fn e(err: Error) -> i64 {
        code(&err)
    }

    fn with<T>(dev: Dev, f: impl FnOnce(&dyn DeviceKey) -> Result<T, i64>) -> Result<T, i64> {
        match dev {
            Dev::Soft(k) => f(&raw_key(k)?),
            Dev::Platform => f(&PlatformKey),
        }
    }

    pub fn blind(dev: Dev, input: &[u8], dst: &[u8], tag_info: &[u8], key_info: &[u8], bad: i64) -> Result<(String, [u8; 32]), i64> {
        with(dev, |d| blind_slot(d, input, dst, tag_info, key_info, bad))
    }

    /// One call of the module, as seam.blood's `call` makes it.
    pub fn call(op: i64, dev: Dev, store: &[u8], a: &[u8], b: &[u8], c: &[u8], random: &[u8]) -> Answer {
        let mut rng = Stream::of(random);
        let out = with(dev, |d| run(op, d, store, a, b, c, &mut rng))?;
        if rng.short {
            return Err(RANDOM);
        }
        Ok((rng.at as u64, out))
    }

    fn run(op: i64, d: &dyn DeviceKey, store: &[u8], a: &[u8], b: &[u8], c: &[u8], rng: &mut Stream) -> Result<Vec<u8>, i64> {
        match op {
            REBUILD_RANKED | KEY_OPERATIONS | FIND_IN_ENTRIES_RANKED | REBUILD | FIND_IN_ENTRIES => {
                let list = entries(a)?;
                return Ok(match op {
                    KEY_OPERATIONS => (vulti_core::quick::key_operations(&list) as u64).to_le_bytes().to_vec(),
                    REBUILD_RANKED => {
                        let recent = texts(b)?;
                        j(&QuickStore::rebuild_ranked(d, &list, &recent, number(c)?, rng).map_err(e)?).into_bytes()
                    }
                    REBUILD => j(&QuickStore::rebuild(d, &list, number(c)?, rng).map_err(e)?).into_bytes(),
                    FIND_IN_ENTRIES_RANKED => {
                        let recent = texts(b)?;
                        found_json(&QuickStore::find_in_entries_ranked(&list, &recent, text(c)?).map_err(e)?)
                    }
                    _ => found_json(&QuickStore::find_in_entries(&list, text(c)?).map_err(e)?),
                });
            }
            SHARED_ITEM => {
                let item: Item = serde_json::from_slice(a).map_err(|_| MALFORMED)?;
                return Ok(j(&vulti_core::quick::shared_item(&item)).into_bytes());
            }
            NORMALIZE_HOST => return Ok(vulti_core::quick::normalize_host(text(a)?).map_err(e)?.into_bytes()),
            RELEASED_SITE => return Ok(j(&vulti_core::quick::released_site(text(a)?)).into_bytes()),
            _ => {}
        }
        let mut s: QuickStore = serde_json::from_slice(store).map_err(|_| MALFORMED)?;
        match op {
            GET => return Ok(j(&s.get(d, text(a)?).map_err(e)?).into_bytes()),
            FIND => return Ok(found_json(&s.find(d, text(a)?).map_err(e)?)),
            FIND_WITH_FILES => return Ok(found_json(&s.find_with_files(d, text(a)?).map_err(e)?)),
            PASSKEYS => {
                let allow: Vec<Vec<u8>> = parts(b)?.into_iter().map(<[u8]>::to_vec).collect();
                return Ok(j(&s.passkeys(d, text(a)?, &allow).map_err(e)?).into_bytes());
            }
            PUT => {
                let creds: Vec<Credential> = serde_json::from_slice(b).map_err(|_| MALFORMED)?;
                s.put(d, text(a)?, &creds, rng).map_err(e)?;
            }
            UPSERT | UPSERT_EDIT => {
                let cred: Credential = serde_json::from_slice(b).map_err(|_| MALFORMED)?;
                if op == UPSERT {
                    s.upsert(d, text(a)?, cred, rng).map_err(e)?;
                } else {
                    s.upsert_edit(d, text(a)?, text(c)?, cred, rng).map_err(e)?;
                }
            }
            ADD_DECOYS => s.add_decoys(number(a)?, rng),
            STORE => {
                assert_eq!(s.is_empty(), s.len() == 0);
                let mut out = (s.len() as u64).to_le_bytes().to_vec();
                out.extend_from_slice(j(&s).as_bytes());
                return Ok(out);
            }
            _ => return Err(MALFORMED),
        }
        Ok(j(&s).into_bytes())
    }
}

// ------------------------------------------------------------ generating

/// A seeded generator for the tests (splitmix64): a failure replays.
pub struct Gen(pub u64);

impl Gen {
    pub fn next(&mut self) -> u64 {
        self.0 = self.0.wrapping_add(0x9e37_79b9_7f4a_7c15);
        let mut z = self.0;
        z = (z ^ (z >> 30)).wrapping_mul(0xbf58_476d_1ce4_e5b9);
        z = (z ^ (z >> 27)).wrapping_mul(0x94d0_49bb_1331_11eb);
        z ^ (z >> 31)
    }
    pub fn below(&mut self, n: usize) -> usize {
        (self.next() % n as u64) as usize
    }
    pub fn chance(&mut self, percent: u64) -> bool {
        self.next() % 100 < percent
    }
    pub fn bytes(&mut self, n: usize) -> Vec<u8> {
        let mut out = vec![0u8; n];
        for chunk in out.chunks_mut(8) {
            let x = self.next().to_le_bytes();
            chunk.copy_from_slice(&x[..chunk.len()]);
        }
        out
    }
    pub fn pick<'a, T: ?Sized>(&mut self, of: &[&'a T]) -> &'a T {
        of[self.below(of.len())]
    }
    /// A device key: random bytes below the group order, almost surely.
    pub fn key(&mut self) -> [u8; 32] {
        let mut k: [u8; 32] = self.bytes(32).try_into().unwrap();
        k[0] &= 0x7f;
        k[31] |= 1;
        k
    }
}

pub mod make {
    //! Random inputs: hosts in every form the host rule knows, texts that
    //! need escapes, logins, entries.
    use super::Gen;
    use std::collections::BTreeMap;
    use vulti_core::blob::FileRef;
    use vulti_core::item::Item;
    use vulti_core::passkey::Passkey;
    use vulti_core::totp::{Algorithm, Totp};
    use vulti_core::vault::{Credential, Entry};

    const DOMAINS: &[&str] = &[
        "example.com", "bank.co.uk", "github.com", "github.io", "alice.github.io", "google.de",
        "google.com", "login.microsoftonline.com", "live.com", "acme.okta.com", "okta.com",
        "www.okta.com", "evil.okta.com", "acme.eu.auth0.com", "blog.wordpress.com", "wordpress.com",
        "www.wordpress.com", "team.atlassian.net", "s3.amazonaws.com", "bucket.s3.amazonaws.com",
        "x.compute-1.amazonaws.com", "a.blob.core.windows.net", "tumblr.com", "www.tumblr.com",
        "localhost", "nas", "163", "163.com", "xn--bcher-kva.example", "xn--a.com", "a.b.c.d.e.example.org",
        "city.kawasaki.jp", "foo.city.kawasaki.jp", "www.ck", "foo.ck", "com", "co.uk", "example.invalidtld",
        "a-b.example.com", "-a.example.com", "1.example.com", "nas.01", "foo.123", "foo.0x1g", "0x.com",
        "gov.uk", "www.gov.uk", "service.gov.uk", "bbc.co.uk", "login.bbc.co.uk",
    ];
    const ADDRESSES: &[&str] = &[
        "10.0.0.1", "10.0.0.01", "5.5.0.01", "010.0.0.1", "127.1", "0x7f.1", "0X7F.0.0.1", "192.168.257",
        "1.2.3.4.", "2130706433", "0x7f000001", "256.1.1.1", "1.2.3.4.5", "1.2.3.08", "0x.0x.0x.0x",
        "1.2.0xffff", "1.0xffffff", "0.0.0.0", "255.255.255.255", "1.2.3.256", "4294967295.1",
        "18446744073709551616.1", "99999999999999999999999.1", "::1", "[::1]", "[2001:DB8::1]",
        "2001:db8:0:0:0:0:0:1", "[::ffff:1.2.3.4]", "::ffff:102:304", "[fe80::1%eth0]", "[::01.2.3.4]",
        "[1::2::3]", "[1.2.3.4]", "1:2:3:4:5:6:7:8", "1:2:3:4:5:6:7:8:9", "::", "[::]", "1::", "[",
        "]", "[]", "[a]", "::1.2.3.4", "1:2:3:4:5:6:1.2.3.4", "0:0:0:0:0:ffff:1.2.3.4",
    ];
    const ODD: &[&str] = &[
        "", " ", ".", "..", "bank.com..", ".bank.com", "a..b.com", "bank.com:8443", "jo@bank.com",
        "bank.com/x", "a_b.com", "a'b.com", "a*b.com", "bücher.example", "ＢＡＮＫ.com", "b%61nk.com",
        "bаnk.com", "name:github", "tax return", "Tax  Return", "ΟΔΟΣ", "ΑΣ ΣΑΣ", "İstanbul", "ǅ",
        "\u{2028}", "a\u{a0}b", "\u{feff}github.com", "github.com\u{200b}", "ß", "ſ", "K",
    ];

    /// A host as a vault, a page or a person has it: a known shape, in
    /// some spelling.
    pub fn host(g: &mut Gen) -> String {
        let base = match g.below(20) {
            0..=10 => g.pick(DOMAINS).to_string(),
            11..=13 => g.pick(ADDRESSES).to_string(),
            14 => g.pick(ODD).to_string(),
            15 => format!("{}.{}", label(g), g.pick(DOMAINS)),
            16 => format!("{}.{}.{}.{}", g.below(300), g.below(300), g.below(300), g.below(300)),
            17 => format!("{}.{}", label(g), label(g)),
            18 => (0..1 + g.below(4)).map(|_| number(g)).collect::<Vec<_>>().join("."),
            _ => {
                // Long: around the 253 limit.
                let n = 240 + g.below(20);
                let mut s = String::new();
                while s.len() < n {
                    s.push_str(&label(g));
                    s.push('.');
                }
                s.truncate(n);
                s + ".com"
            }
        };
        spell(g, base)
    }

    fn number(g: &mut Gen) -> String {
        match g.below(6) {
            0 => format!("0x{:x}", g.next() >> g.below(64)),
            1 => format!("0{:o}", g.next() >> (32 + g.below(32))),
            2 => "0".into(),
            3 => "0x".into(),
            _ => format!("{}", g.below(600)),
        }
    }

    fn label(g: &mut Gen) -> String {
        let n = 1 + g.below(8);
        (0..n).map(|_| g.pick::<str>(&["a", "b", "c", "x", "y", "z", "0", "7", "-", "w"])).collect()
    }

    /// The same host as it may be typed: case, a trailing dot, white space.
    pub fn spell(g: &mut Gen, mut s: String) -> String {
        if g.chance(15) {
            s = s.to_uppercase();
        }
        if g.chance(15) {
            s.push('.');
        }
        if g.chance(4) {
            s.push('.');
        }
        if g.chance(8) {
            s = format!(" {s}\t");
        }
        if g.chance(3) {
            s = format!("[{s}]");
        }
        s
    }

    const PIECES: &[&str] = &[
        "a", "b", "kim", "jo", "@", ".", " ", "\"", "\\", "/", "\n", "\t", "\u{0}", "\u{1f}", "\u{7f}",
        "é", "ß", "Σ", "ς", "日本", "🔑", "\u{2028}", "\u{2029}", "\u{feff}", "<", ">", "&", "'", "\u{8}",
        "\u{c}", "\r", "0", "9", "-", "_", ":", "{", "}", "[", "]", ",",
    ];

    pub fn text(g: &mut Gen, max: usize) -> String {
        let n = g.below(max + 1);
        (0..n).map(|_| g.pick::<str>(PIECES)).collect()
    }

    pub fn word(g: &mut Gen) -> String {
        let n = 1 + g.below(10);
        (0..n).map(|_| (b'a' + g.below(26) as u8) as char).collect()
    }

    pub fn totp(g: &mut Gen) -> Totp {
        Totp {
            secret: (0..16 + g.below(17)).map(|_| g.pick::<str>(&["A", "B", "C", "2", "7", "Z"])).collect(),
            issuer: text(g, 4),
            account: text(g, 4),
            digits: [6, 7, 8, 0, 255][g.below(5)],
            period: [30, 60, 0, u32::MAX][g.below(4)],
            algorithm: [Algorithm::Sha1, Algorithm::Sha256, Algorithm::Sha512][g.below(3)],
            piece: if g.chance(50) { 0 } else { 1 + g.below(255) as u8 },
            alone: g.chance(25),
            fixed: g.chance(25),
        }
    }

    const RP_IDS: &[&str] = &[
        "example.com", "login.example.com", "github.com", "acme.okta.com", "okta.com", "bank.co.uk",
        "Example.com", "example.com.", "10.0.0.1", "localhost", "a_b.com", "",
    ];

    pub fn passkey(g: &mut Gen) -> Passkey {
        Passkey {
            rp_id: g.pick(RP_IDS).to_string(),
            credential_id: { let n = [16, 16, 1, 0, 32][g.below(5)]; g.bytes(n) },
            user_handle: { let n = 1 + g.below(8); g.bytes(n) },
            user_name: text(g, 4),
            user_display_name: text(g, 3),
            private_key: g.bytes(32),
            created_at: g.next() >> g.below(64),
        }
    }

    pub fn credential(g: &mut Gen) -> Credential {
        Credential {
            username: if g.chance(60) { g.pick::<str>(&["kim", "jo", "", "a@b.c"]).to_string() } else { text(g, 6) },
            password: if g.chance(15) { String::new() } else { text(g, 12) },
            totp: g.chance(30).then(|| totp(g)),
            notes: if g.chance(30) { text(g, 30) } else { String::new() },
            passkey: g.chance(15).then(|| passkey(g)),
            recent: g.chance(20),
            home: if g.chance(10) { g.pick(DOMAINS).to_string() } else { String::new() },
        }
    }

    /// A login whose slot plaintext (length, JSON, padding) is exactly
    /// `bucket` bytes more or less `off`: the padding's boundary.
    pub fn at_boundary(g: &mut Gen, bucket: usize, off: isize) -> Credential {
        let mut c = Credential { username: "u".into(), password: "pw".into(), ..Credential::default() };
        let base = serde_json::to_vec(&[&c]).unwrap().len() + 4;
        let want = (bucket as isize + off) as usize;
        c.username = "u".repeat(1 + want.saturating_sub(base));
        let _ = g;
        c
    }

    const KINDS: &[&str] = &["card", "identity", "wifi", "note", "ssh", "secret", "passport", ""];
    const FIELD_KEYS: &[&str] = &[
        "cardholder", "number", "expiry", "cvv", "pin", "network", "bank", "document", "name", "issuer",
        "issued", "expires", "ssid", "password", "security", "public_key", "private_key", "key_id",
        "signer", "type", "value", "photos", "other",
    ];
    const FIELD_VALUES: &[&str] = &[
        "", " ", "4242 4242 4242 4242", "4242424242424242", "5555555555554444", "378282246310005", "1234",
        "Kim Lee", " AJ ", "Passport", "passport", "Driver licence", "AUS", "12/29", "Home WiFi", "WPA",
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIJ me@laptop", "ssh-ed25519 AAAA", "garbage", "two", "Visa",
        "ANZ", "Private key", "ΟΔΟΣ", "tax.return", "a\nb",
    ];
    const TITLES: &[&str] = &[
        "", " ", "Visa", "Harbour Farm", "ANZ Visa •• 4242", "Home", "My Passport", "Tax Return 2025",
        "tax.return", "A b", "x y", "«Quoted» (words)", "ΟΔΟΣ ΑΣ", "İstanbul Kart", "note", "card", "wifi",
        "id", "github", "Example.com", "a.b c.d", "one  two\tthree", "ǅ ǅ", "日本 語", "'s-Hertogenbosch 5",
        "e\u{301}cole libre", "²³ ½¼", "_under_ -dash-", "Ⅷ Ⅸ",
    ];

    pub fn item(g: &mut Gen) -> Item {
        let mut fields = BTreeMap::new();
        for _ in 0..g.below(7) {
            fields.insert(g.pick(FIELD_KEYS).to_string(), g.pick(FIELD_VALUES).to_string());
        }
        Item {
            kind: g.pick(KINDS).to_string(),
            title: if g.chance(80) { g.pick(TITLES).to_string() } else { text(g, 6) },
            fields,
            folder: if g.chance(10) { "Taxes/2025".into() } else { String::new() },
        }
    }

    pub fn file(g: &mut Gen) -> FileRef {
        FileRef {
            label: if g.chance(80) { g.pick(TITLES).to_string() } else { text(g, 6) },
            name: format!("{}.pdf", word(g)),
            mime: "application/pdf".into(),
            size: g.next() >> g.below(64),
            blob: hex::encode(g.bytes(32)),
            key: if g.chance(80) { hex::encode(g.bytes(32)) } else { String::new() },
            folder: if g.chance(20) { "Taxes/2025".into() } else { String::new() },
        }
    }

    /// A vault entry of any kind: a login, a code, a passkey, a file, an
    /// item; live, deleted or retired; marked quick or not.
    pub fn entry(g: &mut Gen, id: usize) -> Entry {
        let mut e = Entry {
            id: format!("id{id}"),
            quick: g.chance(85),
            created_at: g.below(1000) as u64,
            updated_at: g.below(1000) as u64,
            deleted: g.chance(5),
            retired_at: if g.chance(5) { 7 } else { 0 },
            ..Entry::default()
        };
        match g.below(10) {
            0 => {
                e.file = Some(file(g));
            }
            1 | 2 => {
                e.item = Some(item(g));
                e.notes = text(g, 10);
                if g.chance(40) {
                    e.totp = Some(totp(g));
                }
            }
            _ => {
                e.host = host(g);
                e.username = if g.chance(70) { g.pick::<str>(&["kim", "jo", "", "a@b.c"]).to_string() } else { text(g, 6) };
                e.password = if g.chance(15) { String::new() } else { text(g, 12) };
                e.notes = if g.chance(30) { text(g, 30) } else { String::new() };
                e.totp = g.chance(30).then(|| totp(g));
                e.passkey = g.chance(12).then(|| passkey(g));
                if g.chance(20) {
                    e.alt_hosts = (0..1 + g.below(4)).map(|_| host(g)).collect();
                }
                if g.chance(2) {
                    e.alt_hosts = (0..14).map(|i| format!("alt{i}.example.com")).collect();
                }
            }
        }
        // What a share package makes: a file or an item marked quick.
        if g.chance(5) {
            e.item = Some(item(g));
        }
        e
    }

    /// Entries, each its JSON after its length: what the seam takes.
    pub fn packed(entries: &[Entry]) -> Vec<u8> {
        let mut out = Vec::new();
        for e in entries {
            let j = serde_json::to_vec(e).unwrap();
            out.extend_from_slice(&(j.len() as u32).to_be_bytes());
            out.extend_from_slice(&j);
        }
        out
    }

    pub fn packed_texts<T: AsRef<[u8]>>(texts: &[T]) -> Vec<u8> {
        let mut out = Vec::new();
        for t in texts {
            out.extend_from_slice(&(t.as_ref().len() as u32).to_be_bytes());
            out.extend_from_slice(t.as_ref());
        }
        out
    }

    const SIDES: &[&str] = &["", "", "www.", "admin.", "accounts.", "a.b.", "www.admin.", "WWW."];

    /// Hosts of one or two sites, whole: what an ask for a code has to tell apart.
    pub fn sided(g: &mut Gen, sites: &[String]) -> String {
        let h = format!("{}{}", g.pick(SIDES), sites[g.below(sites.len())]);
        if g.chance(10) { host(g) } else if g.chance(20) { spell(g, h) } else { h }
    }

    /// Logins under few names on few sites, most with a code that a store may hold.
    pub fn coded(g: &mut Gen, sites: &[String]) -> Vec<Entry> {
        let one = totp(g);
        (0..1 + g.below(6)).map(|i| {
            let mut e = entry(g, i);
            e.item = None;
            e.file = None;
            e.host = sided(g, sites);
            e.username = g.pick::<str>(&["kim", "kim", "kim", "jo", ""]).to_string();
            if g.chance(85) {
                let mut t = if g.chance(25) { one.clone() } else { totp(g) };
                if g.chance(85) { t.fixed = false; }
                if g.chance(85) && t.piece == 0 { t.piece = 1; }
                if g.chance(4) { t.secret.clear(); }
                e.totp = Some(t);
            }
            // A shared login whose code its owner keeps (`owner_code` of the apps' entry): a code with nothing in it, that stays alone.
            if g.chance(8) { e.totp = Some(Totp::owner_marker()); }
            if g.chance(20) { e.alt_hosts = (0..1 + g.below(2)).map(|_| sided(g, sites)).collect(); }
            e
        }).collect()
    }

    /// What a person may type for these entries, and what they may not.
    pub fn query(g: &mut Gen, entries: &[Entry]) -> String {
        let e = (!entries.is_empty()).then(|| &entries[g.below(entries.len())]);
        match (g.below(10), e) {
            (0..=2, Some(e)) if !e.host.is_empty() => {
                let h = e.host.clone();
                if g.chance(50) { h } else { h.split('.').next().unwrap_or("").to_string() }
            }
            (3, Some(e)) => match (&e.item, &e.file) {
                (Some(i), _) => {
                    if g.chance(50) { i.title.clone() } else { i.title.split_whitespace().next().unwrap_or("").to_string() }
                }
                (_, Some(f)) => f.label.clone(),
                _ => e.alt_hosts.first().cloned().unwrap_or_default(),
            },
            (4, _) => g.pick::<str>(&["card", "id", "wifi", "note", "ssh", "passport", "CARD", " Note. "]).to_string(),
            (5, _) => g.pick(TITLES).to_string(),
            (6, _) => g.pick(ODD).to_string(),
            _ => host(g),
        }
    }
}

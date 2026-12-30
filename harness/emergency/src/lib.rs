//! EXPERIMENT (reports/crypto/emergency.md). Two sides of the same calls:
//! [`blood`], the one function blood/emergency exports, and [`rust`],
//! vulti-core's emergency.rs itself, driven the same way: same inputs, same
//! random bytes, the answer in the same bytes. [`craft`] makes the texts and
//! sealed shares the module never writes but may be given.
//!
//! Nothing here prints a key, a passphrase or a share: a failing case is
//! named by its seed and number, which replay it.

pub mod gen;
pub mod run;

use core::convert::Infallible;
use rand_core::{TryCryptoRng, TryRng};
use vulti_core::Error;

pub const BAD_ARG: i64 = -101;
pub const TOO_SMALL: i64 = -102;
pub const NO_RANDOM: i64 = -119;
/// Not a code of the library: the call trapped.
pub const TRAPPED: i64 = -999;
/// Not a code of the library: an error of the Rust that has no code here.
pub const OTHER: i64 = -998;

pub fn code(e: &Error) -> i64 {
    match e {
        Error::BadDeviceId => -111,
        Error::BadPassphrase => -112,
        Error::Malformed => -113,
        Error::Decrypt => -114,
        Error::EpochMismatch => -115,
        Error::NotAPair => -116,
        Error::OtherVault => -117,
        Error::BadPoint => -118,
        _ => OTHER,
    }
}

// The operations (seam.blood, `call`).
pub const SEAL_KEY: i64 = 1;
pub const DECOY_KEY: i64 = 2;
pub const SEAL_CODE: i64 = 3;
pub const DECOY_CODE: i64 = 4;
pub const IS_KEY: i64 = 5;
pub const OPEN: i64 = 6;
pub const RESTORE_PAIR: i64 = 7;
pub const HIDDEN_RANDOM: i64 = 8;
pub const HIDDEN_SEAL: i64 = 9;
pub const DECOY_SEALED: i64 = 10;
pub const HIDDEN_OPEN: i64 = 11;
pub const HIDDEN_SHARE_FOR: i64 = 12;
pub const SPARE_FROM: i64 = 13;
pub const SAME: i64 = 14;
pub const MEMBERS_OF: i64 = 15;
pub const IS_KEY_ID: i64 = 16;

/// What a call gives: its tag and what follows, or a code.
pub type Answer = Result<(bool, Vec<u8>), i64>;

/// The arguments of a call.
#[derive(Clone, Copy, Default)]
pub struct Args<'a> {
    pub n: u64,
    pub a: &'a [u8],
    pub b: &'a [u8],
    pub c: &'a [u8],
    pub d: &'a [u8],
    pub random: &'a [u8],
}

pub mod blood {
    use super::*;

    extern "C" {
        fn vem_call(
            op: i64, n: u64, a: *const u8, al: usize, b: *const u8, bl: usize, c: *const u8, cl: usize, d: *const u8, dl: usize,
            r: *const u8, rl: usize, u: *mut u8, ul: usize, o: *mut u8, ol: usize,
        ) -> i64;
        #[cfg(feature = "bench")]
        fn vem_again(
            op: i64, times: u64, n: u64, a: *const u8, al: usize, b: *const u8, bl: usize, c: *const u8, cl: usize, d: *const u8, dl: usize,
        ) -> i64;
        fn blood_last_trap_code() -> i32;
    }

    /// The operation `times` times on inputs read once (bench/bench.blood).
    #[cfg(feature = "bench")]
    pub fn again(op: i64, times: u64, x: Args) -> i64 {
        let r = unsafe {
            vem_again(
                op, times, x.n, x.a.as_ptr(), x.a.len(), x.b.as_ptr(), x.b.len(), x.c.as_ptr(), x.c.len(), x.d.as_ptr(), x.d.len(),
            )
        };
        assert!(unsafe { blood_last_trap_code() } == 0 && r > 0, "{op}: {r}");
        r
    }

    /// The answer, and how many random bytes were taken.
    pub fn call(op: i64, x: Args) -> (Answer, u64) {
        let mut out = vec![0xa5; 16384];
        let mut used = [0u8; 8];
        let r = unsafe {
            vem_call(
                op, x.n, x.a.as_ptr(), x.a.len(), x.b.as_ptr(), x.b.len(), x.c.as_ptr(), x.c.len(), x.d.as_ptr(), x.d.len(),
                x.random.as_ptr(), x.random.len(), used.as_mut_ptr(), 8, out.as_mut_ptr(), out.len(),
            )
        };
        let answer = if unsafe { blood_last_trap_code() } != 0 || r == 0 {
            Err(TRAPPED)
        } else if r < 0 {
            Err(r)
        } else {
            Ok((out[0] == 1, out[1..r as usize].to_vec()))
        };
        (answer, u64::from_le_bytes(used))
    }
}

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

pub mod rust {
    use super::*;
    use vulti_core::emergency::*;
    use vulti_core::sharing::KeyShare;

    fn share(json: &[u8]) -> Result<KeyShare, i64> {
        serde_json::from_slice(json).map_err(|_| BAD_ARG)
    }

    fn text(b: &[u8]) -> Result<&str, i64> {
        std::str::from_utf8(b).map_err(|_| BAD_ARG)
    }

    fn hidden(b: &[u8]) -> Result<HiddenKey, i64> {
        HiddenKey::from_bytes(b).ok_or(BAD_ARG)
    }

    fn json(k: &KeyShare) -> Vec<u8> {
        serde_json::to_vec(k).unwrap()
    }

    fn opened(o: &OpenedKey, own: &[u8]) -> Result<Vec<u8>, i64> {
        let mut out = vec![o.epoch.to_be_bytes().to_vec()];
        out.push(o.spare.as_ref().map_or(vec![], |s| [&[1][..], s].concat()));
        match o.share_for(&share(own)?) {
            Ok(k) => {
                out.push(0u64.to_le_bytes().to_vec());
                out.push(json(&k));
            }
            Err(e) => out.push((-code(&e)).to_le_bytes().to_vec()),
        }
        Ok(pieces(out))
    }

    pub fn call(op: i64, x: Args) -> (Answer, u64) {
        let mut rng = Stream::of(x.random);
        let r = one(op, x, &mut rng);
        (if rng.short { Err(NO_RANDOM) } else { r }, rng.at as u64)
    }

    fn one(op: i64, x: Args, rng: &mut Stream) -> Answer {
        let c = |e: Error| code(&e);
        let yes = |b: Vec<u8>| Ok((true, b));
        match op {
            SEAL_KEY => yes(seal_emergency_key(&share(x.a)?, text(x.b)?, rng).map_err(c)?.into_bytes()),
            DECOY_KEY => yes(decoy_emergency_key(x.n as u32, text(x.b)?, rng).map_err(c)?.into_bytes()),
            SEAL_CODE => yes(seal_emergency_code(&share(x.a)?, x.c, text(x.b)?, rng).map_err(c)?.into_bytes()),
            DECOY_CODE => yes(decoy_emergency_code(x.n as u32, text(x.b)?, rng).map_err(c)?.into_bytes()),
            IS_KEY => Ok((is_emergency_key(text(x.a)?), vec![])),
            OPEN => yes(opened(&open_emergency_key(text(x.a)?, text(x.b)?).map_err(c)?, x.c)?),
            RESTORE_PAIR => {
                let h = hidden(x.a)?;
                let (a, b) = (h.open(x.b).map_err(c)?, h.open(x.c).map_err(c)?);
                let group = p384::PublicKey::from_sec1_bytes(x.d).map_err(|_| BAD_ARG)?;
                let (four, five) = restore_pair(&a, &b, &group).map_err(c)?;
                yes(pieces([json(&four), json(&five)]))
            }
            HIDDEN_RANDOM => yes(HiddenKey::random(rng).to_bytes()),
            HIDDEN_SEAL => yes(hidden(x.a)?.seal(&share(x.b)?, rng).map_err(c)?),
            DECOY_SEALED => yes(HiddenKey::decoy_sealed(rng)),
            HIDDEN_OPEN => yes(opened(&hidden(x.a)?.open(x.b).map_err(c)?, x.c)?),
            HIDDEN_SHARE_FOR => yes(pieces([json(&hidden(x.a)?.share_for(&share(x.b)?).map_err(c)?)])),
            SPARE_FROM => {
                let h = hidden(x.a)?;
                let code = open_emergency_key(text(x.b)?, text(x.d)?).map_err(c)?;
                yes(opened(&h.spare_from(&code).map_err(c)?, x.c)?)
            }
            SAME => Ok((hidden(x.a)? == hidden(x.b)?, vec![])),
            MEMBERS_OF => yes(export_members(x.a)),
            IS_KEY_ID => Ok((is_key_id(x.n as u8), vec![])),
            _ => Err(BAD_ARG),
        }
    }
}

/// The Rust side of `blood::again`: the same numbers come out.
#[cfg(feature = "bench")]
pub mod rust_again {
    use super::*;
    use std::hint::black_box;
    use vulti_core::emergency::*;
    use vulti_core::sharing::KeyShare;

    pub fn again(op: i64, times: u64, x: Args) -> i64 {
        let share = |b: &[u8]| -> KeyShare { serde_json::from_slice(b).unwrap() };
        let text = |b| std::str::from_utf8(b).unwrap();
        let hidden = |b: &[u8]| HiddenKey::from_bytes(b).unwrap();
        let rng = &mut vulti_core::rng::OsRng;
        let run = |f: &mut dyn FnMut() -> u64| (0..times).map(|_| black_box(f())).sum::<u64>() as i64;
        // `n` sets of inputs in turn, each argument a list.
        let nth = |mut all: &[u8], i: usize| -> Vec<u8> {
            for _ in 0..i { all = &all[4 + u32::from_be_bytes(all[..4].try_into().unwrap()) as usize..] }
            all[4..4 + u32::from_be_bytes(all[..4].try_into().unwrap()) as usize].to_vec()
        };
        let n = x.n as usize;
        let mut i = 0;
        let mut next = move || { i += 1; (i - 1) % n };
        match op {
            SEAL_KEY => {
                let (k, p) = (share(x.a), text(x.b));
                run(&mut || seal_emergency_key(&k, p, rng).unwrap().len() as u64)
            }
            DECOY_KEY => run(&mut || decoy_emergency_key(x.n as u32, text(x.b), rng).unwrap().len() as u64),
            SEAL_CODE => {
                let (k, p) = (share(x.a), text(x.b));
                run(&mut || seal_emergency_code(&k, x.c, p, rng).unwrap().len() as u64)
            }
            DECOY_CODE => run(&mut || decoy_emergency_code(x.n as u32, text(x.b), rng).unwrap().len() as u64),
            IS_KEY => {
                let t = text(x.a);
                run(&mut || is_emergency_key(black_box(t)) as u64)
            }
            OPEN => {
                let (t, p) = (text(x.a), text(x.b));
                run(&mut || (open_emergency_key(t, p).unwrap().epoch & 1) as u64 + 1)
            }
            RESTORE_PAIR => {
                let all: Vec<_> = (0..n).map(|i| {
                    let h = hidden(&nth(x.a, i));
                    (h.open(&nth(x.b, i)).unwrap(), h.open(&nth(x.c, i)).unwrap(), p384::PublicKey::from_sec1_bytes(&nth(x.d, i)).unwrap())
                }).collect();
                run(&mut || { let (a, b, group) = &all[next()]; restore_pair(a, b, group).unwrap().0.id as u64 })
            }
            HIDDEN_RANDOM => run(&mut || black_box(HiddenKey::random(rng).to_bytes()).len() as u64 / 16),
            HIDDEN_SEAL => {
                let all: Vec<_> = (0..n).map(|i| (hidden(&nth(x.a, i)), share(&nth(x.b, i)))).collect();
                run(&mut || { let (h, k) = &all[next()]; h.seal(k, rng).unwrap().len() as u64 })
            }
            DECOY_SEALED => run(&mut || black_box(HiddenKey::decoy_sealed(rng)).len() as u64),
            HIDDEN_OPEN => {
                let all: Vec<_> = (0..n).map(|i| (hidden(&nth(x.a, i)), nth(x.b, i))).collect();
                run(&mut || { let (h, b) = &all[next()]; (h.open(b).unwrap().epoch & 1) as u64 + 1 })
            }
            HIDDEN_SHARE_FOR => {
                let all: Vec<_> = (0..n).map(|i| (hidden(&nth(x.a, i)).open(&nth(x.c, i)).unwrap(), share(&nth(x.b, i)))).collect();
                run(&mut || { let (o, own) = &all[next()]; o.share_for(own).unwrap().id as u64 })
            }
            SPARE_FROM => {
                let h = hidden(x.a);
                let code = open_emergency_key(text(x.b), text(x.d)).unwrap();
                run(&mut || (h.spare_from(&code).unwrap().epoch & 1) as u64 + 1)
            }
            SAME => {
                let (a, b) = (hidden(x.a), hidden(x.b));
                #[inline(never)]
                fn probe(a: &HiddenKey, b: &HiddenKey) -> bool {
                    black_box(a == b)
                }
                run(&mut || probe(black_box(&a), black_box(&b)) as u64)
            }
            MEMBERS_OF => run(&mut || black_box(export_members(black_box(x.a))).len() as u64),
            _ => panic!("{op}"),
        }
    }
}

/// What no honest device writes: any body under any header.
pub mod craft {
    use chacha20poly1305::aead::{Aead, KeyInit, Payload};
    use chacha20poly1305::{ChaCha20Poly1305, Nonce};

    /// PBKDF2-HMAC-SHA256, one block out.
    pub fn pbkdf2(passphrase: &[u8], salt: &[u8], rounds: u32) -> [u8; 32] {
        use hmac::Mac;
        let mac = <hmac::Hmac<sha2::Sha256> as hmac::KeyInit>::new_from_slice(passphrase).unwrap();
        let mut m = mac.clone();
        m.update(salt);
        m.update(&1u32.to_be_bytes());
        let mut u: [u8; 32] = m.finalize().into_bytes().into();
        let mut out = u;
        for _ in 1..rounds {
            let mut m = mac.clone();
            m.update(&u);
            u = m.finalize().into_bytes().into();
            out.iter_mut().zip(u).for_each(|(o, x)| *o ^= x);
        }
        out
    }

    fn seal(key: &[u8; 32], nonce: &[u8], aad: &[u8], body: &[u8]) -> Vec<u8> {
        ChaCha20Poly1305::new(key.into()).encrypt(Nonce::from_slice(nonce), Payload { msg: body, aad }).unwrap()
    }

    /// The bytes of a QR text: `random` is the salt and the nonce.
    pub fn text(version: u8, log2: u8, body: &[u8], passphrase: &str, random: &[u8; 28]) -> Vec<u8> {
        let key = pbkdf2(passphrase.trim().as_bytes(), &random[..16], 1 << log2);
        let aad = [b"vulti/emergency/v1".as_slice(), &[version, log2]].concat();
        [&[version, log2][..], random, &seal(&key, &random[16..], &aad, body)].concat()
    }

    /// A share sealed under a hidden key.
    pub fn sealed(hidden: &[u8], format: u8, id: u8, body: &[u8], nonce: &[u8; 12]) -> Vec<u8> {
        let label = b"vulti/emergency/key/v2".as_slice();
        let mut key = [0; 32];
        hkdf::Hkdf::<sha2::Sha256>::new(None, hidden).expand(label, &mut key).unwrap();
        [&[format][..], nonce, &seal(&key, nonce, &[label, &[id, format]].concat(), body)].concat()
    }
}

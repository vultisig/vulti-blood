//! EXPERIMENT (reports/crypto/passkey.md). Two sides of the same operations:
//! [`blood`], the functions blood/passkey exports, and [`rust`], vulti-core's
//! passkey.rs itself (branch align-core) through its public functions. Both
//! answer with the same bytes in the same frames, or one of the codes below.
//!
//! Nothing here prints a key: a failing case is named by its seed and number,
//! which replay it.

pub const NONE: i64 = -1;
pub const BAD_ARG: i64 = -101;
pub const TOO_SMALL: i64 = -102;
pub const BAD_PASSKEY: i64 = -201;
pub const MALFORMED: i64 = -202;
pub const NO_RANDOM: i64 = -203;
pub const UNKNOWN_DOMAIN: i64 = -204;
pub const VALID: i64 = 1;
pub const INVALID: i64 = 2;
/// Not a code of the library: the call trapped.
pub const TRAPPED: i64 = -999;
/// Not a code of the library: the Rust side panicked.
pub const PANICKED: i64 = -998;

/// The bytes an operation gives, or its code.
pub type Out = Result<Vec<u8>, i64>;

pub const COSE: i64 = 0;
pub const SPKI: i64 = 1;
pub const IDENTITY: i64 = 2;

pub const BASE64URL: i64 = 0;
pub const CLIENT_DATA: i64 = 1;
pub const RP_ID: i64 = 2;

/// One part of a framed answer: its length (u32, little-endian), its bytes.
pub fn part(out: &mut Vec<u8>, x: &[u8]) {
    out.extend_from_slice(&(x.len() as u32).to_le_bytes());
    out.extend_from_slice(x);
}

/// A framed list: a count, then each as a part.
pub fn list<T: AsRef<[u8]>>(items: &[T]) -> Vec<u8> {
    let mut out = (items.len() as u32).to_le_bytes().to_vec();
    for i in items {
        part(&mut out, i.as_ref());
    }
    out
}

/// The parts of a framed answer of exactly `n` parts with nothing after.
pub fn parts(mut b: &[u8], n: usize) -> Option<Vec<Vec<u8>>> {
    let mut out = Vec::new();
    for _ in 0..n {
        let len = u32::from_le_bytes(b.get(..4)?.try_into().ok()?) as usize;
        out.push(b.get(4..4 + len)?.to_vec());
        b = &b[4 + len..];
    }
    b.is_empty().then_some(out)
}

/// A framed list's parts.
pub fn unlist(b: &[u8]) -> Option<Vec<Vec<u8>>> {
    let n = u32::from_le_bytes(b.get(..4)?.try_into().ok()?) as usize;
    parts(&b[4..], n)
}

pub mod vectors;

pub mod blood {
    use super::{Out, TRAPPED};

    type P = *const u8;
    extern "C" {
        fn vpk_create(rp: P, rl: usize, uh: P, ul: usize, un: P, nl: usize, ud: P, dl: usize, now: u64, r: P, rnl: usize, o: *mut u8, ol: usize) -> i64;
        fn vpk_json(j: P, jl: usize, o: *mut u8, ol: usize) -> i64;
        fn vpk_public(what: i64, j: P, jl: usize, o: *mut u8, ol: usize) -> i64;
        fn vpk_register(j: P, jl: usize, h: P, hl: usize, o: *mut u8, ol: usize) -> i64;
        fn vpk_assert(j: P, jl: usize, h: P, hl: usize, o: *mut u8, ol: usize) -> i64;
        fn vpk_pick(p: P, pl: usize, rp: P, rl: usize, a: P, al: usize, o: *mut u8, ol: usize) -> i64;
        fn vpk_identities(l: P, ll: usize, o: *mut u8, ol: usize) -> i64;
        fn vpk_folds(l: P, ll: usize, d: P, dl: usize, o: *mut u8, ol: usize) -> i64;
        fn vpk_text(what: i64, a: P, al: usize, b: P, bl: usize, c: P, cl: usize, o: *mut u8, ol: usize) -> i64;
        fn vpk_cbor(what: i64, n: i64, d: P, dl: usize, o: *mut u8, ol: usize) -> i64;
        fn vpk_verify(k: P, kl: usize, m: P, ml: usize, s: P, sl: usize) -> i64;
        fn blood_last_trap_code() -> i32;
    }

    /// The trap code of the last call on this thread (0: none).
    pub fn last_trap() -> i32 {
        unsafe { blood_last_trap_code() }
    }

    /// The room is filled with a pattern first, so bytes that were not
    /// written do not pass for an answer. Every answer starts with 01; a 0
    /// or a trap code is a trap.
    fn out(cap: usize, f: impl FnOnce(*mut u8, usize) -> i64) -> Out {
        let mut o = vec![0xa5u8; cap + 1];
        let r = f(o.as_mut_ptr(), cap + 1);
        if last_trap() != 0 || r == 0 {
            return Err(TRAPPED);
        }
        if r < 0 {
            return Err(r);
        }
        if o[0] != 1 {
            return Err(TRAPPED);
        }
        o.truncate(r as usize);
        o.remove(0);
        Ok(o)
    }

    pub fn create(rp_id: &str, user_handle: &[u8], user_name: &str, shown: &str, now: u64, random: &[u8]) -> Out {
        out(4096 + 6 * (rp_id.len() + user_name.len() + shown.len()), |o, ol| unsafe {
            vpk_create(
                rp_id.as_ptr(), rp_id.len(), user_handle.as_ptr(), user_handle.len(), user_name.as_ptr(), user_name.len(),
                shown.as_ptr(), shown.len(), now, random.as_ptr(), random.len(), o, ol,
            )
        })
    }

    pub fn json(json: &[u8]) -> Out {
        out(6 * json.len() + 1024, |o, ol| unsafe { vpk_json(json.as_ptr(), json.len(), o, ol) })
    }

    pub fn public(what: i64, json: &[u8]) -> Out {
        out(json.len() + 1024, |o, ol| unsafe { vpk_public(what, json.as_ptr(), json.len(), o, ol) })
    }

    pub fn register(json: &[u8], hash: &[u8]) -> Out {
        out(2 * json.len() + 1024, |o, ol| unsafe { vpk_register(json.as_ptr(), json.len(), hash.as_ptr(), hash.len(), o, ol) })
    }

    pub fn assert(json: &[u8], hash: &[u8]) -> Out {
        out(json.len() + 1024, |o, ol| unsafe { vpk_assert(json.as_ptr(), json.len(), hash.as_ptr(), hash.len(), o, ol) })
    }

    pub fn pick(passkeys: &[u8], rp_id: &str, allow: &[u8]) -> Out {
        out(6 * passkeys.len() + 8192, |o, ol| unsafe {
            vpk_pick(passkeys.as_ptr(), passkeys.len(), rp_id.as_ptr(), rp_id.len(), allow.as_ptr(), allow.len(), o, ol)
        })
    }

    pub fn identities(entries: &[u8]) -> Out {
        out(entries.len() + 1024, |o, ol| unsafe { vpk_identities(entries.as_ptr(), entries.len(), o, ol) })
    }

    pub fn folds(entries: &[u8], domains: &[u8]) -> Out {
        out(entries.len() + 1024, |o, ol| unsafe {
            vpk_folds(entries.as_ptr(), entries.len(), domains.as_ptr(), domains.len(), o, ol)
        })
    }

    pub fn text(what: i64, a: &[u8], b: &[u8], c: &[u8]) -> Out {
        out(8 * (a.len() + b.len() + c.len()) + 256, |o, ol| unsafe {
            vpk_text(what, a.as_ptr(), a.len(), b.as_ptr(), b.len(), c.as_ptr(), c.len(), o, ol)
        })
    }

    pub fn cbor(what: i64, n: i64, data: &[u8]) -> Out {
        out(data.len() + 16, |o, ol| unsafe { vpk_cbor(what, n, data.as_ptr(), data.len(), o, ol) })
    }

    /// VALID or INVALID (TRAPPED on a trap).
    pub fn verify(key: &[u8], msg: &[u8], der: &[u8]) -> i64 {
        let r = unsafe { vpk_verify(key.as_ptr(), key.len(), msg.as_ptr(), msg.len(), der.as_ptr(), der.len()) };
        if last_trap() != 0 || r == 0 { TRAPPED } else { r }
    }
}

/// vulti-core's passkey.rs, through its public functions only.
pub mod rust {
    use super::*;
    use core::convert::Infallible;
    use rand_core::{TryCryptoRng, TryRng};
    use vulti_core::passkey::{self, Passkey};
    use vulti_core::vault::Entry;
    use vulti_core::Error;

    /// The caller's bytes as Rust's `rng`: each used once, in order. It
    /// panics when they give out (a `CryptoRng` cannot fail), so it is given
    /// enough; `at` says how many were asked for.
    pub struct Given<'a> {
        pub bytes: &'a [u8],
        pub at: usize,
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
            let end = self.at + dst.len();
            dst.copy_from_slice(&self.bytes[self.at..end]);
            self.at = end;
            Ok(())
        }
    }

    impl TryCryptoRng for Given<'_> {}

    fn code(e: Error) -> i64 {
        match e {
            Error::BadPasskey => BAD_PASSKEY,
            Error::Malformed => MALFORMED,
            // No other error can come out of passkey.rs.
            _ => PANICKED,
        }
    }

    fn parse(json: &[u8]) -> Result<Passkey, i64> {
        serde_json::from_slice::<Passkey>(json).map_err(|_| NONE)
    }

    /// The passkey's JSON, and how many bytes of `random` were asked for.
    pub fn create(rp_id: &str, user_handle: &[u8], user_name: &str, shown: &str, now: u64, random: &[u8]) -> (Out, usize) {
        let mut rng = Given { bytes: random, at: 0 };
        let r = Passkey::create(rp_id, user_handle, user_name, shown, now, &mut rng)
            .map(|p| serde_json::to_vec(&p).unwrap())
            .map_err(code);
        (r, rng.at)
    }

    pub fn json(json: &[u8]) -> Out {
        Ok(serde_json::to_vec(&parse(json)?).unwrap())
    }

    pub fn public(what: i64, json: &[u8]) -> Out {
        let p = parse(json)?;
        match what {
            COSE => p.public_key_cose().map_err(code),
            SPKI => p.public_key_spki().map_err(code),
            IDENTITY => Ok(identity(&p.identity())),
            _ => Err(BAD_ARG),
        }
    }

    fn identity(id: &passkey::Identity) -> Vec<u8> {
        let mut b = Vec::new();
        part(&mut b, id.rp_id.as_bytes());
        part(&mut b, &id.credential_id);
        part(&mut b, &id.user_handle);
        part(&mut b, id.user_name.as_bytes());
        b
    }

    pub fn register(json: &[u8], hash: &[u8]) -> Out {
        let p = parse(json)?;
        let r = p.register(hash).map_err(code)?;
        let mut b = Vec::new();
        part(&mut b, &r.credential_id);
        part(&mut b, &r.attestation_object);
        part(&mut b, &r.authenticator_data);
        part(&mut b, &r.public_key_cose);
        part(&mut b, &r.public_key_spki);
        Ok(b)
    }

    pub fn assert(json: &[u8], hash: &[u8]) -> Out {
        let p = parse(json)?;
        let a = p.assert(hash).map_err(code)?;
        let mut b = Vec::new();
        part(&mut b, &a.credential_id);
        part(&mut b, &a.user_handle);
        part(&mut b, &a.authenticator_data);
        part(&mut b, &a.signature);
        Ok(b)
    }

    pub fn pick(passkeys: &[u8], rp_id: &str, allow: &[u8]) -> Out {
        let allow = unlist(allow).ok_or(BAD_ARG)?;
        let mut all = Vec::new();
        for j in unlist(passkeys).ok_or(BAD_ARG)? {
            all.push(parse(&j)?);
        }
        let picked: Vec<Vec<u8>> = passkey::pick(&all, rp_id, &allow).iter().map(|p| serde_json::to_vec(p).unwrap()).collect();
        Ok(list(&picked))
    }

    fn entries(src: &[u8]) -> Result<Vec<Entry>, i64> {
        let mut all = Vec::new();
        for j in unlist(src).ok_or(NONE)? {
            all.push(serde_json::from_slice::<Entry>(&j).map_err(|_| NONE)?);
        }
        Ok(all)
    }

    pub fn identities(src: &[u8]) -> Out {
        let ids = passkey::identities(&entries(src)?);
        let mut b = (ids.len() as u32).to_le_bytes().to_vec();
        for id in &ids {
            b.extend_from_slice(&identity(id));
        }
        Ok(b)
    }

    pub fn folds(src: &[u8]) -> Out {
        let fs = passkey::folds(&entries(src)?);
        let mut b = (fs.len() as u32).to_le_bytes().to_vec();
        for f in &fs {
            part(&mut b, f.passkey.as_bytes());
            part(&mut b, f.login.as_bytes());
        }
        Ok(b)
    }

    /// `check_rp_id` is private to the crate: what `create` stores as the
    /// rpId is its answer, and `create` refuses what it refuses.
    pub fn text(what: i64, a: &[u8], b: &[u8], c: &[u8]) -> Out {
        let s = |x: &[u8]| std::str::from_utf8(x).map(str::to_owned).map_err(|_| BAD_ARG);
        match what {
            BASE64URL => Ok(passkey::base64url(a).into_bytes()),
            CLIENT_DATA => Ok(passkey::client_data_json(&s(a)?, b, &s(c)?).into_bytes()),
            RP_ID => {
                let rp = s(a)?;
                let random = [1u8; 48];
                let mut rng = Given { bytes: &random, at: 0 };
                Passkey::create(&rp, b"u", "", "", 0, &mut rng).map(|p| p.rp_id.clone().into_bytes()).map_err(code)
            }
            _ => Err(BAD_ARG),
        }
    }

    /// What the Public Suffix List (the `psl` crate Vulti pins) says of the
    /// hosts and rpIds of these entries: the list Blood's `folds` is handed.
    /// Each name is cleaned as `normalize_host` cleans it before it asks.
    pub fn domains(src: &[u8]) -> Vec<u8> {
        let mut names: Vec<String> = Vec::new();
        let mut add = |h: &str| {
            let h = h.trim();
            let h = h.strip_suffix('.').unwrap_or(h).to_ascii_lowercase();
            if !names.contains(&h) {
                names.push(h);
            }
        };
        if let Ok(es) = entries(src) {
            for e in &es {
                add(e.host.trim().trim_end_matches('.'));
                if let Some(p) = &e.passkey {
                    add(&p.rp_id);
                }
            }
        }
        let mut b = (names.len() as u32).to_le_bytes().to_vec();
        for n in &names {
            part(&mut b, n.as_bytes());
            part(&mut b, psl::domain_str(n).unwrap_or("").as_bytes());
        }
        b
    }

    /// Whether `der` is `key`'s (SEC1) signature of `msg`, by the `p256`
    /// crate alone.
    pub fn verify(key: &[u8], msg: &[u8], der: &[u8]) -> i64 {
        use p256::ecdsa::{signature::Verifier, Signature, VerifyingKey};
        let (Ok(vk), Ok(sig)) = (VerifyingKey::from_sec1_bytes(key), Signature::from_der(der)) else {
            return INVALID;
        };
        if vk.verify(msg, &sig).is_ok() { VALID } else { INVALID }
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

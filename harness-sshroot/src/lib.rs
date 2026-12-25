//! EXPERIMENT (reports/crypto/sshroot.md). Two sides of the same
//! operations: [`blood`], the functions blood/sshroot exports, and
//! [`rust`], the real modules `vulti_core::ssh` and `vulti_core::frost`,
//! driven through their public functions. Both answer with the bytes, or
//! one of the codes below.
//!
//! RANDOMNESS. `vulti_core::frost::commit` draws from the system through the
//! getrandom crate. This harness is built with that crate's "custom" backend
//! (.cargo/config.toml), which [`stream`] is: the bytes of the case, on this
//! thread, once. So the reference is the real module, not a transcription.
//!
//! Every key here is dealt from a test generator. Nothing here prints a
//! share, a nonce or a random byte: a failing case is named by its seed and
//! number, which replay it.

#[cfg(not(getrandom_backend = "custom"))]
compile_error!("run cargo inside harness-sshroot: .cargo/config.toml sets the getrandom backend");

pub mod cases;
pub mod run;

pub const BAD_DEVICE_ID: i64 = -1;
pub const BAD_POINT: i64 = -2;
pub const MALFORMED: i64 = -3;
pub const DECRYPT: i64 = -4;
pub const NOT_SIGNABLE: i64 = -5;
pub const SIGN_FAILED: i64 = -6;
pub const BAD_SSH_KEY: i64 = -7;
pub const BAD_ARG: i64 = -101;
pub const ROOM: i64 = -102;
pub const NONE: i64 = -103;
/// Not a code of the library: the call trapped.
pub const TRAPPED: i64 = -999;
/// Not a code of the library: an error of vulti-core none of these
/// functions should give.
pub const OTHER: i64 = -998;

pub fn not_enough(need: u64, have: u64) -> i64 {
    -10000 - (need * 256 + have) as i64
}

/// The bytes an operation gives, or its code.
pub type Out = Result<Vec<u8>, i64>;

/// The public description of a root, as fields a test can spoil.
#[derive(Clone)]
pub struct Pub {
    pub epoch: u32,
    pub threshold: u8,
    pub group: [u8; 32],
    pub members: Vec<(u8, [u8; 32])>,
    pub cosigners: Vec<(u8, [u8; 32])>,
}

/// A member's share of a root. No `Debug`: it holds a secret.
#[derive(Clone)]
pub struct Share {
    pub id: u8,
    pub secret: [u8; 32],
    pub public: Pub,
}

/// A device and the bytes it sent.
pub type Part = (u8, Vec<u8>);

/// The getrandom crate's backend: this thread's bytes, given once.
pub mod stream {
    use std::cell::RefCell;

    thread_local! {
        static BYTES: RefCell<Option<(Vec<u8>, usize)>> = const { RefCell::new(None) };
    }

    /// Runs `f` with `bytes` as the system's random bytes; gives how many
    /// it took too. Asking for more than there are is a failure of the
    /// system generator.
    pub fn with<T>(bytes: &[u8], f: impl FnOnce() -> T) -> (T, usize) {
        BYTES.with(|b| *b.borrow_mut() = Some((bytes.to_vec(), 0)));
        let r = f();
        let used = BYTES.with(|b| b.borrow_mut().take()).map_or(0, |(_, at)| at);
        (r, used)
    }

    #[no_mangle]
    unsafe extern "Rust" fn __getrandom_v03_custom(dest: *mut u8, len: usize) -> Result<(), getrandom::Error> {
        BYTES.with(|b| {
            let mut b = b.borrow_mut();
            let Some((bytes, at)) = b.as_mut() else { return Err(getrandom::Error::UNSUPPORTED) };
            if *at + len > bytes.len() {
                return Err(getrandom::Error::UNEXPECTED);
            }
            // SAFETY: getrandom gives `len` writable bytes at `dest`.
            unsafe { std::ptr::copy_nonoverlapping(bytes.as_ptr().add(*at), dest, len) };
            *at += len;
            Ok(())
        })
    }
}

pub mod blood {
    use super::*;

    type P = *const u8;
    type U = usize;

    extern "C" {
        fn vr_key_blob(kind: u32, k: P, kl: U, o: *mut u8, ol: U) -> i64;
        fn vr_key_type(b: P, bl: U) -> i64;
        fn vr_authorized_key(b: P, bl: U, c: P, cl: U, o: *mut u8, ol: U) -> i64;
        fn vr_authorized_key_blob(l: P, ll: U, o: *mut u8, ol: U) -> i64;
        fn vr_fingerprint(b: P, bl: U, o: *mut u8, ol: U) -> i64;
        fn vr_signature(kind: u32, s: P, sl: U, o: *mut u8, ol: U) -> i64;
        fn vr_signable(d: P, dl: U, k: P, kl: U, o: *mut u8, ol: U) -> i64;
        fn vr_check_ed25519(d: P, dl: U, k: P, kl: U, p: P, pl: U) -> i64;
        fn vr_agent_body_length(h: P, hl: U) -> i64;
        fn vr_agent_request(b: P, bl: U, o: *mut u8, ol: U) -> i64;
        fn vr_agent_identities(k: P, kl: U, o: *mut u8, ol: U) -> i64;
        fn vr_agent_signature(s: P, sl: U, o: *mut u8, ol: U) -> i64;
        fn vr_agent_failure(o: *mut u8, ol: U) -> i64;
        fn vr_root_context(v: P, vl: U, epoch: u32, p: P, pl: U, o: *mut u8, ol: U) -> i64;
        fn vr_public_key(p: P, pl: U, k: P, kl: U, o: *mut u8, ol: U) -> i64;
        fn vr_commit(s: P, sl: U, k: P, kl: U, r: P, rl: U, o: *mut u8, ol: U) -> i64;
        fn vr_sign_share(
            s: P, sl: U, k: P, kl: U, nk: P, nkl: U, r: P, rl: U, d: P, dl: U, key: P, keyl: U, c: P, cl: U,
            o: *mut u8, ol: U,
        ) -> i64;
        fn vr_cosign(
            s: P, sl: U, k: P, kl: U, d: P, dl: U, key: P, keyl: U, asker: u32, ac: P, acl: U, r: P, rl: U,
            o: *mut u8, ol: U,
        ) -> i64;
        fn vr_aggregate(
            p: P, pl: U, k: P, kl: U, d: P, dl: U, key: P, keyl: U, c: P, cl: U, s: P, sl: U, o: *mut u8, ol: U,
        ) -> i64;
        fn vr_bench(
            op: u32, reps: u64, s: P, sl: U, k: P, kl: U, d: P, dl: U, key: P, keyl: U, r: P, rl: U, c: P, cl: U, z: P, zl: U, o: P, ol: U,
        ) -> i64;
        fn blood_last_trap_code() -> i32;
    }

    /// The trap code of the last call on this thread (0: none).
    pub fn last_trap() -> i32 {
        unsafe { blood_last_trap_code() }
    }

    thread_local! {
        static CLOCK: std::cell::Cell<(Option<std::time::Instant>, f64)> = const { std::cell::Cell::new((None, 0.0)) };
    }

    #[no_mangle]
    extern "C" fn vr_host_tick(start: i32) -> i32 {
        CLOCK.with(|c| {
            let now = std::time::Instant::now();
            c.set(match c.get().0 {
                _ if start == 1 => (Some(now), 0.0),
                Some(from) => (None, (now - from).as_secs_f64()),
                None => (None, f64::NAN),
            });
        });
        0
    }

    /// One operation `reps` times inside Blood (seam_bench.blood): seconds.
    #[allow(clippy::too_many_arguments)]
    pub fn timed(
        op: u32, reps: u64, share: Option<&Share>, key_id: &[u8], data: &[u8], key: &[u8], random: &[u8; 64], commitments: &[Part],
        shares: &[Part], other: &[u8],
    ) -> f64 {
        let (s, c, z) = (share.map(pack_share).unwrap_or_default(), pack_parts(commitments), pack_parts(shares));
        let r = unsafe {
            vr_bench(
                op, reps, s.as_ptr(), s.len(), key_id.as_ptr(), key_id.len(), data.as_ptr(), data.len(), key.as_ptr(), key.len(),
                random.as_ptr(), 64, c.as_ptr(), c.len(), z.as_ptr(), z.len(), other.as_ptr(), other.len(),
            )
        };
        assert_eq!(code(r), 1, "operation {op}");
        CLOCK.with(|c| c.get().1)
    }

    fn code(r: i64) -> i64 {
        if r == 0 || last_trap() != 0 {
            TRAPPED
        } else {
            r
        }
    }

    /// The room is filled with a pattern first, so bytes that were not
    /// written do not pass for an answer.
    fn out(cap: usize, f: impl FnOnce(*mut u8, usize) -> i64) -> Out {
        let mut o = vec![0xa5u8; cap];
        let r = code(f(o.as_mut_ptr(), cap));
        if r < 0 {
            return Err(r);
        }
        o.truncate(r as usize - 1);
        Ok(o)
    }

    pub fn pack_public(p: &Pub) -> Vec<u8> {
        let mut b = p.epoch.to_be_bytes().to_vec();
        b.push(p.threshold);
        b.extend_from_slice(&p.group);
        for list in [&p.members, &p.cosigners] {
            b.push(list.len() as u8);
            for (id, point) in list {
                b.push(*id);
                b.extend_from_slice(point);
            }
        }
        b
    }

    pub fn pack_share(s: &Share) -> Vec<u8> {
        let mut b = vec![s.id];
        b.extend_from_slice(&s.secret);
        b.extend_from_slice(&pack_public(&s.public));
        b
    }

    fn pack_parts(parts: &[Part]) -> Vec<u8> {
        let mut b = Vec::new();
        for (id, bytes) in parts {
            b.push(*id);
            b.extend_from_slice(&(bytes.len() as u16).to_be_bytes());
            b.extend_from_slice(bytes);
        }
        b
    }

    pub fn ed25519_blob(k: &[u8; 32]) -> Out {
        out(200, |o, ol| unsafe { vr_key_blob(1, k.as_ptr(), 32, o, ol) })
    }
    pub fn ecdsa_blob(k: &[u8]) -> Out {
        out(200, |o, ol| unsafe { vr_key_blob(2, k.as_ptr(), k.len(), o, ol) })
    }
    /// 1 or 2.
    pub fn key_type(b: &[u8]) -> Result<i64, i64> {
        let r = code(unsafe { vr_key_type(b.as_ptr(), b.len()) });
        if r < 0 { Err(r) } else { Ok(r) }
    }
    pub fn authorized_key(b: &[u8], comment: &str) -> Out {
        out(400 + 2 * b.len() + comment.len(), |o, ol| unsafe {
            vr_authorized_key(b.as_ptr(), b.len(), comment.as_ptr(), comment.len(), o, ol)
        })
    }
    pub fn authorized_key_blob(line: &str) -> Out {
        out(line.len() + 8, |o, ol| unsafe { vr_authorized_key_blob(line.as_ptr(), line.len(), o, ol) })
    }
    pub fn fingerprint(b: &[u8]) -> Out {
        out(80, |o, ol| unsafe { vr_fingerprint(b.as_ptr(), b.len(), o, ol) })
    }
    pub fn ed25519_signature(s: &[u8; 64]) -> Out {
        out(200, |o, ol| unsafe { vr_signature(1, s.as_ptr(), 64, o, ol) })
    }
    pub fn ecdsa_signature(der: &[u8]) -> Out {
        out(200, |o, ol| unsafe { vr_signature(2, der.as_ptr(), der.len(), o, ol) })
    }
    pub fn signable(data: &[u8], key: &[u8]) -> Out {
        out(2 * data.len() + 32, |o, ol| unsafe {
            vr_signable(data.as_ptr(), data.len(), key.as_ptr(), key.len(), o, ol)
        })
    }
    pub fn check_ed25519(data: &[u8], key: &[u8], public: &[u8; 32]) -> Result<(), i64> {
        let r = code(unsafe { vr_check_ed25519(data.as_ptr(), data.len(), key.as_ptr(), key.len(), public.as_ptr(), 32) });
        if r == 1 { Ok(()) } else { Err(r) }
    }
    pub fn agent_body_length(h: &[u8]) -> Option<u32> {
        match code(unsafe { vr_agent_body_length(h.as_ptr(), h.len()) }) {
            NONE => None,
            r if r > 0 => Some((r - 1) as u32),
            r => panic!("vr_agent_body_length: code {r}"),
        }
    }
    pub fn agent_request(body: &[u8]) -> Out {
        out(body.len() + 16, |o, ol| unsafe { vr_agent_request(body.as_ptr(), body.len(), o, ol) })
    }
    pub fn agent_identities(keys: &[(Vec<u8>, String)]) -> Out {
        let mut b = Vec::new();
        for (blob, comment) in keys {
            for s in [&blob[..], comment.as_bytes()] {
                b.extend_from_slice(&(s.len() as u32).to_be_bytes());
                b.extend_from_slice(s);
            }
        }
        out(b.len() + 16, |o, ol| unsafe { vr_agent_identities(b.as_ptr(), b.len(), o, ol) })
    }
    pub fn agent_signature(s: &[u8]) -> Out {
        out(s.len() + 16, |o, ol| unsafe { vr_agent_signature(s.as_ptr(), s.len(), o, ol) })
    }
    pub fn agent_failure() -> Out {
        out(16, |o, ol| unsafe { vr_agent_failure(o, ol) })
    }
    pub fn root_context(vault: &[u8], epoch: u32, participants: &[u8]) -> Out {
        out(vault.len() + participants.len() + 64, |o, ol| unsafe {
            vr_root_context(vault.as_ptr(), vault.len(), epoch, participants.as_ptr(), participants.len(), o, ol)
        })
    }
    pub fn public_key(p: &Pub, key_id: &[u8]) -> Out {
        let p = pack_public(p);
        out(32, |o, ol| unsafe { vr_public_key(p.as_ptr(), p.len(), key_id.as_ptr(), key_id.len(), o, ol) })
    }
    pub fn commit(s: &Share, key_id: &[u8], random: &[u8; 64]) -> Out {
        let s = pack_share(s);
        out(64, |o, ol| unsafe {
            vr_commit(s.as_ptr(), s.len(), key_id.as_ptr(), key_id.len(), random.as_ptr(), 64, o, ol)
        })
    }
    #[allow(clippy::too_many_arguments)]
    pub fn sign_share(
        s: &Share, key_id: &[u8], nonce_key_id: &[u8], random: &[u8; 64], data: &[u8], key: &[u8], commitments: &[Part],
    ) -> Out {
        let (s, c) = (pack_share(s), pack_parts(commitments));
        out(32, |o, ol| unsafe {
            vr_sign_share(
                s.as_ptr(), s.len(), key_id.as_ptr(), key_id.len(), nonce_key_id.as_ptr(), nonce_key_id.len(),
                random.as_ptr(), 64, data.as_ptr(), data.len(), key.as_ptr(), key.len(), c.as_ptr(), c.len(), o, ol,
            )
        })
    }
    /// The commitment (64) then the share (32).
    pub fn cosign(s: &Share, key_id: &[u8], data: &[u8], key: &[u8], asker: u8, asker_c: &[u8], random: &[u8; 64]) -> Out {
        let s = pack_share(s);
        out(96, |o, ol| unsafe {
            vr_cosign(
                s.as_ptr(), s.len(), key_id.as_ptr(), key_id.len(), data.as_ptr(), data.len(), key.as_ptr(), key.len(),
                asker as u32, asker_c.as_ptr(), asker_c.len(), random.as_ptr(), 64, o, ol,
            )
        })
    }
    pub fn aggregate(p: &Pub, key_id: &[u8], data: &[u8], key: &[u8], commitments: &[Part], shares: &[Part]) -> Out {
        let (p, c, s) = (pack_public(p), pack_parts(commitments), pack_parts(shares));
        out(64, |o, ol| unsafe {
            vr_aggregate(
                p.as_ptr(), p.len(), key_id.as_ptr(), key_id.len(), data.as_ptr(), data.len(), key.as_ptr(), key.len(),
                c.as_ptr(), c.len(), s.as_ptr(), s.len(), o, ol,
            )
        })
    }
}

pub mod rust {
    use super::*;
    use std::collections::BTreeMap;
    use vulti_core::frost::{self, RootShare};
    use vulti_core::sharing::PublicShares;
    use vulti_core::ssh::{self, AgentRequest, Signable, SshUse};
    use vulti_core::{Ed25519, EdPublic, Error};

    pub fn code(e: Error) -> i64 {
        match e {
            Error::BadDeviceId => BAD_DEVICE_ID,
            Error::BadPoint => BAD_POINT,
            Error::Malformed => MALFORMED,
            Error::Decrypt => DECRYPT,
            Error::NotSignable => NOT_SIGNABLE,
            Error::SignFailed => SIGN_FAILED,
            Error::BadSshKey => BAD_SSH_KEY,
            Error::NotEnoughDevices { need, have } => not_enough(need as u64, have as u64),
            _ => OTHER,
        }
    }

    /// As the core reads one from JSON: each point an `EdPublic`.
    pub fn public(p: &Pub) -> Result<PublicShares<Ed25519>, i64> {
        let point = |b: &[u8; 32]| EdPublic::from_bytes(b).map_err(code);
        let map = |l: &[(u8, [u8; 32])]| l.iter().map(|(id, b)| Ok((*id, point(b)?))).collect::<Result<BTreeMap<_, _>, i64>>();
        Ok(PublicShares {
            epoch: p.epoch,
            threshold: p.threshold,
            group_public: point(&p.group)?,
            verification_shares: map(&p.members)?,
            cosigners: map(&p.cosigners)?,
        })
    }

    /// The core's share, through its own `Deserialize` (its secret is
    /// private): a secret that is no scalar is refused there.
    pub fn share(s: &Share) -> Result<RootShare, i64> {
        let public = public(&s.public)?;
        let json = serde_json::json!({ "id": s.id, "secret": s.secret, "public": public });
        serde_json::from_value(json).map_err(|_| MALFORMED)
    }

    /// A share the core made, as the fields that cross.
    pub fn fields(s: &RootShare) -> Share {
        let v = serde_json::to_value(s).unwrap();
        let secret: Vec<u8> = serde_json::from_value(v["secret"].clone()).unwrap();
        let list = |m: &BTreeMap<u8, EdPublic>| m.iter().map(|(id, p)| (*id, p.to_bytes())).collect();
        Share {
            id: s.id,
            secret: secret.try_into().unwrap(),
            public: Pub {
                epoch: s.public.epoch,
                threshold: s.public.threshold,
                group: s.public.group_public.to_bytes(),
                members: list(&s.public.verification_shares),
                cosigners: list(&s.public.cosigners),
            },
        }
    }

    fn parts(p: &[Part]) -> BTreeMap<u8, Vec<u8>> {
        p.iter().cloned().collect()
    }

    fn put(out: &mut Vec<u8>, s: &[u8]) {
        out.extend_from_slice(&(s.len() as u32).to_be_bytes());
        out.extend_from_slice(s);
    }

    /// Runs `f` with these random bytes. All 64 are taken or none.
    fn drawn<T>(random: &[u8; 64], f: impl FnOnce() -> T) -> T {
        let (r, used) = stream::with(random, f);
        assert!(used == 64 || used == 0, "commit took {used} random bytes");
        r
    }

    pub fn ed25519_blob(k: &[u8; 32]) -> Out {
        Ok(ssh::ed25519_blob(k))
    }
    pub fn ecdsa_blob(k: &[u8]) -> Out {
        ssh::ecdsa_p256_blob(k).map_err(code)
    }
    pub fn key_type(b: &[u8]) -> Result<i64, i64> {
        match ssh::key_type(b).map_err(code)? {
            ssh::ED25519 => Ok(1),
            ssh::ECDSA_P256 => Ok(2),
            _ => Err(OTHER),
        }
    }
    pub fn authorized_key(b: &[u8], comment: &str) -> Out {
        ssh::authorized_key(b, comment).map(String::into_bytes).map_err(code)
    }
    pub fn authorized_key_blob(line: &str) -> Out {
        ssh::authorized_key_blob(line).map_err(code)
    }
    pub fn fingerprint(b: &[u8]) -> Out {
        Ok(ssh::fingerprint(b).into_bytes())
    }
    pub fn ed25519_signature(s: &[u8; 64]) -> Out {
        Ok(ssh::ed25519_signature(s))
    }
    pub fn ecdsa_signature(der: &[u8]) -> Out {
        ssh::ecdsa_p256_signature(der).map_err(code)
    }

    /// As blood/sshroot's `vr_signable` writes what parsed.
    pub fn signable(data: &[u8], key: &[u8]) -> Out {
        let s = Signable::parse(data, key).map_err(code)?;
        let mut b = Vec::new();
        match s.what() {
            SshUse::Login { user, host_key } => {
                b.push(1);
                put(&mut b, user.as_bytes());
                match host_key {
                    Some(h) => {
                        b.push(1);
                        put(&mut b, h);
                    }
                    None => b.push(0),
                }
            }
            SshUse::Signature { namespace } => {
                b.push(2);
                put(&mut b, namespace.as_bytes());
            }
        }
        put(&mut b, s.bytes());
        Ok(b)
    }

    pub fn agent_body_length(h: &[u8]) -> Option<u32> {
        ssh::agent_body_length(h)
    }
    pub fn agent_request(body: &[u8]) -> Out {
        let mut b = Vec::new();
        match ssh::agent_request(body) {
            AgentRequest::Identities => b.push(1),
            AgentRequest::Sign { key, data } => {
                b.push(2);
                put(&mut b, &key);
                put(&mut b, &data);
            }
            AgentRequest::Other => b.push(3),
        }
        Ok(b)
    }
    pub fn agent_identities(keys: &[(Vec<u8>, String)]) -> Out {
        Ok(ssh::agent_identities(keys))
    }
    pub fn agent_signature(s: &[u8]) -> Out {
        Ok(ssh::agent_signature(s))
    }
    pub fn agent_failure() -> Out {
        Ok(ssh::agent_failure())
    }

    pub fn root_context(vault: &[u8], epoch: u32, participants: &[u8]) -> Out {
        Ok(frost::root_context(vault, epoch, participants))
    }
    pub fn public_key(p: &Pub, key_id: &[u8]) -> Out {
        frost::public_key(&public(p)?, key_id).map(|k| k.to_vec()).map_err(code)
    }
    pub fn commit(s: &Share, key_id: &[u8], random: &[u8; 64]) -> Out {
        let s = share(s)?;
        drawn(random, || frost::commit(&s, key_id)).map(|(_, c)| c).map_err(code)
    }
    #[allow(clippy::too_many_arguments)]
    pub fn sign_share(
        s: &Share, key_id: &[u8], nonce_key_id: &[u8], random: &[u8; 64], data: &[u8], key: &[u8], commitments: &[Part],
    ) -> Out {
        let s = share(s)?;
        let message = Signable::parse(data, key).map_err(code)?;
        let (nonces, _) = drawn(random, || frost::commit(&s, nonce_key_id)).map_err(code)?;
        frost::sign_share(&s, key_id, &message, &parts(commitments), nonces).map_err(code)
    }
    pub fn cosign(s: &Share, key_id: &[u8], data: &[u8], key: &[u8], asker: u8, asker_c: &[u8], random: &[u8; 64]) -> Out {
        let s = share(s)?;
        let message = Signable::parse(data, key).map_err(code)?;
        let c = drawn(random, || frost::cosign(&s, key_id, &message, asker, asker_c)).map_err(code)?;
        Ok([c.commitment, c.share].concat())
    }
    pub fn aggregate(p: &Pub, key_id: &[u8], data: &[u8], key: &[u8], commitments: &[Part], shares: &[Part]) -> Out {
        let p = public(p)?;
        let message = Signable::parse(data, key).map_err(code)?;
        frost::aggregate(&p, key_id, &message, &parts(commitments), &parts(shares)).map(|s| s.to_vec()).map_err(code)
    }

    /// An ordinary Ed25519 verification by ed25519-dalek.
    pub fn verifies(key: &[u8], data: &[u8], signature: &[u8]) -> bool {
        let (Ok(k), Ok(s)) = (<[u8; 32]>::try_from(key), <[u8; 64]>::try_from(signature)) else { return false };
        ed25519_dalek::VerifyingKey::from_bytes(&k)
            .is_ok_and(|k| k.verify_strict(data, &ed25519_dalek::Signature::from_bytes(&s)).is_ok())
    }
}

//! The three places where vulti-core signs with ECDSA: what each leaves of
//! its nonce, whether the signatures are right, their digest for a fixed seed
//! (to compare two trees), and the time. Names, places and counts only.
#[allow(dead_code)]
#[path = "../../src/main.rs"]
mod look;

use look::*;
use p256::ecdsa::signature::{Signer as _, Verifier as _};
use p256::elliptic_curve::{ops::Reduce, sec1::ToSec1Point, Generate};
use rand_core::{TryCryptoRng, TryRng};
use sha2::{Digest, Sha256, Sha384};
use std::collections::BTreeMap;
use std::hint::black_box;
use std::time::Instant;
use p384::elliptic_curve::PrimeField;
use vulti_core::frost::{aggregate, commit, cosign, public_key, sign_share};
use vulti_core::ssh::{ed25519_blob, Signable};
use vulti_core::sharing::{dkg_deal_on, dkg_finalize};
use vulti_core::unlock::partial_unlock;
use vulti_core::Ed25519;
use vulti_core::pairing::{IdentityKey, SoftwareIdentity};
use vulti_core::passkey::Passkey;
use vulti_core::pq_identity::PqIdentity;
use vulti_core::rng::OsRng;
use vulti_core::vault::{UnlockedVault, VaultPublic};

/// SHA-256 of a seed and a counter: test keys that can be made again.
#[derive(Clone)]
struct Seeded([u8; 32], u64);
impl Seeded {
    fn fresh() -> Self {
        let mut s = [0; 32];
        OsRng.try_fill_bytes(&mut s).unwrap();
        Self(s, 0)
    }
}
impl TryRng for Seeded {
    type Error = core::convert::Infallible;
    fn try_next_u32(&mut self) -> Result<u32, Self::Error> {
        let mut b = [0; 4];
        self.try_fill_bytes(&mut b)?;
        Ok(u32::from_le_bytes(b))
    }
    fn try_next_u64(&mut self) -> Result<u64, Self::Error> {
        let mut b = [0; 8];
        self.try_fill_bytes(&mut b)?;
        Ok(u64::from_le_bytes(b))
    }
    fn try_fill_bytes(&mut self, out: &mut [u8]) -> Result<(), Self::Error> {
        for c in out.chunks_mut(32) {
            self.1 += 1;
            let h = Sha256::new().chain_update(self.0).chain_update(self.1.to_be_bytes()).finalize();
            c.copy_from_slice(&h[..c.len()]);
        }
        Ok(())
    }
}
impl TryCryptoRng for Seeded {}

/// A vault's session, and its retire key as vault3.rs derives it from `m`.
fn vault(rng: &mut Seeded) -> (UnlockedVault, p384::ecdsa::SigningKey, vulti_core::pq_identity::PqPublic) {
    let group = p384::PublicKey::from_secret_scalar(&p384::NonZeroScalar::generate_from_rng(rng));
    let k = *p256::NonZeroScalar::generate_from_rng(rng).as_ref();
    let mut m = [0; 32]; // the first bytes that `create` asks for
    rng.clone().try_fill_bytes(&mut m).unwrap();
    let (public, session) = VaultPublic::create(&group, &k, rng).unwrap();
    let mut h = Sha384::new();
    for p in [&b"vulti/retire-ec/v3"[..], &m] {
        h.update((p.len() as u32).to_be_bytes());
        h.update(p);
    }
    let s = <p384::Scalar as Reduce<p384::FieldBytes>>::reduce(&h.finalize());
    let key: p384::ecdsa::SigningKey = Option::<p384::NonZeroScalar>::from(p384::NonZeroScalar::new(s)).unwrap().into();
    assert!(p384::PublicKey::from(key.verifying_key()) == public.retire_ec, "not the vault's key");
    // Its ML-DSA half, by vault3.rs's HKDF.
    let prk = mac(&[0; 32], &[&m]);
    let pq = PqIdentity::from_seed(mac(&prk, &[b"vulti/retire-pq/v3", &[1]])).public();
    (session, key, pq)
}

fn mac(key: &[u8], parts: &[&[u8]]) -> [u8; 32] {
    use hmac::{Hmac, KeyInit, Mac};
    let mut m = <Hmac<Sha256> as KeyInit>::new_from_slice(key).unwrap();
    parts.iter().for_each(|p| m.update(p));
    m.finalize().into_bytes().into()
}

/// Makes a key on another thread. Made here, or read here before the run, its
/// limbs can stay in registers that the call then saves on the stack: the
/// scanner's own copy, which looks like one that the core left.
fn elsewhere<T: Send>(rng: &mut Seeded, f: impl FnOnce(&mut Seeded) -> T + Send) -> T {
    std::thread::scope(|s| s.spawn(|| f(rng)).join().unwrap())
}

const MESSAGE: &[u8] = b"a message to sign";

/// Makes a case, signs under the scanner, and gives the forms to look for and
/// the digest of what came out. Every signature is verified, and is the one
/// that the crate makes with the same key.
fn case(path: &str, rng: &mut Seeded, copy: &mut [u8]) -> (Vec<Form>, [u8; 32]) {
    match path {
        "Passkey::assert" => {
            let p = elsewhere(rng, |r| Passkey::create("x.com", b"user", "jo", "Jo", 5, r).unwrap());
            // Its key is read after the run: before, the scanner's own copy could
            // sit in registers that the call saves on the stack.
            let mut out = None;
            left_by(&mut || out = Some(black_box(&p).assert(&[7; 32]).unwrap()), None, copy);
            let out = out.unwrap();
            let key = p256::ecdsa::SigningKey::from_slice(&p.private_key).unwrap();
            let mut message = out.authenticator_data.clone();
            message.extend([7; 32]);
            check256(&key, &message, &out.signature);
            let digest = Sha256::new().chain_update(&out.authenticator_data).chain_update(&out.signature).chain_update(&out.credential_id).finalize();
            (NistP256::case_of(key, &message).forms, digest.into())
        }
        "SoftwareIdentity::sign" => {
            let again = rng.clone();
            let id = elsewhere(rng, |r| Box::new(SoftwareIdentity::generate(r)));
            let mut out = vec![];
            left_by(&mut || out = black_box(&id).sign(MESSAGE).unwrap(), None, copy);
            let key = p256::ecdsa::SigningKey::generate_from_rng(&mut { again });
            assert!(id.public_key().unwrap().to_sec1_point(false) == key.verifying_key().to_sec1_point(false), "not its key");
            check256(&key, MESSAGE, &out);
            (NistP256::case_of(key, MESSAGE).forms, Sha256::digest(&out).into())
        }
        _ => {
            let (session, key, pq) = vault(rng);
            let mut out = None;
            left_by(&mut || out = Some(black_box(&session).probe_retirement(MESSAGE, rng)), None, copy);
            let (ec, ml) = out.unwrap();
            let sig = p384::ecdsa::Signature::from_der(&ec).unwrap();
            key.verifying_key().verify(MESSAGE, &sig).unwrap();
            let again: p384::ecdsa::Signature = key.sign(MESSAGE);
            assert!(again == sig, "another signature");
            pq.verify_in(b"vulti/retire/v3", MESSAGE, &ml).unwrap();
            let digest = Sha256::new().chain_update(&ec).chain_update(&ml).finalize();
            (NistP384::case_of(key, MESSAGE).forms, digest.into())
        }
    }
}

fn check256(key: &p256::ecdsa::SigningKey, message: &[u8], der: &[u8]) {
    let sig = p256::ecdsa::Signature::from_der(der).unwrap();
    key.verifying_key().verify(message, &sig).unwrap();
    let again: p256::ecdsa::Signature = key.sign(message);
    assert!(again == sig, "another signature");
}

const PATHS: [&str; 3] = ["Passkey::assert", "UnlockedVault::sign_retirement", "SoftwareIdentity::sign"];

fn residue() {
    let mut copy = vec![0u8; AREA];
    for path in PATHS {
        let (mut found, mut forms, mut most) = (BTreeMap::new(), 0, 0);
        for turn in 0..=TIMES {
            let (f, _) = case(path, &mut Seeded::fresh(), &mut copy);
            forms = f.len();
            assert!(copy[..64].iter().all(|b| *b == 0xa5), "more than AREA");
            if turn > 0 {
                most = most.max(used(&copy));
                for f in &f {
                    for (at, n, deep) in runs(&copy, f) {
                        *found.entry((f.name.clone(), at, n, deep)).or_insert(0) += 1;
                    }
                }
            }
        }
        print(&format!("vulti-core: {path}"), forms, most, &found);
    }
}

fn outputs() {
    let mut copy = vec![0u8; AREA];
    for path in PATHS {
        let mut all = Sha256::new();
        for n in 0..200u64 {
            let mut seed = [0; 32];
            seed[..8].copy_from_slice(&n.to_be_bytes());
            all.update(case(path, &mut Seeded(seed, 0), &mut copy).1);
        }
        println!("{path}: 200 seeds, every signature verified; digest of the outputs {}", hex::encode(all.finalize()));
    }
}

// ------------------------------------------ other calls that hold a long-term key

/// A scalar as bytes, limbs and Montgomery limbs. `be`: its bytes are big-endian.
fn scalar<F: PrimeField>(name: &str, x: F, bits: usize, be: bool) -> Vec<Form> {
    let mut mont = x;
    (0..bits).for_each(|_| mont = mont.double());
    let raw = |x: F| x.to_repr().as_ref().to_vec();
    let limbs = |x: F| if be { raw(x).into_iter().rev().collect() } else { raw(x) };
    let form = |form: &str, bytes| Form { name: format!("{name}, {form}"), bytes, least: 8 };
    let mut out = vec![form("limbs", limbs(x)), form("Montgomery limbs", limbs(mont))];
    if be {
        out.push(form("bytes", raw(x)));
    } else {
        // curve25519-dalek computes with five words of 52 bits.
        let n = |i: usize| (0..52).fold(0u64, |w, b| {
            let at = i * 52 + b;
            w | (at < 256 && raw(x)[at / 8] >> (at % 8) & 1 == 1).then_some(1u64 << b).unwrap_or(0)
        });
        out.push(form("52-bit words", (0..5).flat_map(|i| n(i).to_le_bytes()).collect()));
    }
    out
}

/// One member's share of a 2-of-2 key, dealt as devices do, and its scalar.
macro_rules! member {
    ($curve:ty, $scalar:ty) => {{
        let dealt: Vec<_> = [1, 2].map(|d| dkg_deal_on::<$curve>(d, 2, b"test", &mut OsRng).unwrap()).into();
        let dealings: Vec<_> = dealt.iter().map(|(_, d)| d.clone()).collect();
        let part = |me: u8| {
            let mine: BTreeMap<u8, $scalar> = dealt.iter().zip([1, 2]).map(|((s, _), d)| (d, s.share_for(me).unwrap())).collect();
            (dkg_finalize::<$curve>(me, 2, &[1, 2], b"test", &dealings, &mine).unwrap(), mine[&1] + mine[&2])
        };
        let ((share, secret), (other, _)) = (part(1), part(2));
        Box::new((share, secret, other))
    }};
}

const KEY: [u8; 16] = [7; 16];

/// The data of a git commit's signature (tests/frost.rs).
fn git_commit() -> Vec<u8> {
    let mut d = b"SSHSIG".to_vec();
    for p in [&b"git"[..], b"", b"sha512", &sha2::Sha512::digest(b"tree 1234\n")] {
        d.extend((p.len() as u32).to_be_bytes());
        d.extend(p);
    }
    d
}

fn apart<T: Send>(f: impl FnOnce() -> T + Send) -> T {
    std::thread::scope(|s| s.spawn(f).join().unwrap())
}

const KEYS: [&str; 9] = [
    "Passkey::create", "Passkey::register", "Passkey::public_key_cose", "Passkey::public_key_spki", "partial_unlock (P-384 share)", "frost::commit (SSH, Ed25519 share)", "frost::sign_share", "frost::cosign", "VaultPublic::create (retire key)",
];

fn key_case(path: &str, copy: &mut [u8]) -> Vec<Form> {
    let of256 = |p: &Passkey| {
        let key = p256::ecdsa::SigningKey::from_slice(&p.private_key).unwrap();
        scalar("key", *key.as_nonzero_scalar().as_ref(), 256, true)
    };
    match path {
        "Passkey::create" => {
            let mut p = None;
            left_by(&mut || p = Some(Passkey::create("x.com", b"user", "jo", "Jo", 5, &mut OsRng).unwrap()), None, copy);
            of256(&p.unwrap())
        }
        "Passkey::register" => {
            let p = apart(|| Passkey::create("x.com", b"user", "jo", "Jo", 5, &mut OsRng).unwrap());
            left_by(&mut || drop(black_box(p.register(&[7; 32]).unwrap())), None, copy);
            of256(&p)
        }
        "Passkey::public_key_cose" | "Passkey::public_key_spki" => {
            let p = apart(|| Passkey::create("x.com", b"user", "jo", "Jo", 5, &mut OsRng).unwrap());
            let cose = path.ends_with("cose");
            left_by(&mut || drop(black_box(if cose { p.public_key_cose() } else { p.public_key_spki() }.unwrap())), None, copy);
            of256(&p)
        }
        "partial_unlock (P-384 share)" => {
            let m = apart(|| member!(p384::NistP384, p384::Scalar));
            let r = apart(|| Box::new(p384::PublicKey::from_secret_scalar(&p384::NonZeroScalar::generate())));
            left_by(&mut || drop(black_box(partial_unlock(&m.0, &r, &mut OsRng).unwrap())), None, copy);
            let public = p384::PublicKey::from_secret_scalar(&p384::NonZeroScalar::new(m.1).unwrap());
            assert!(public == *m.0.public.verification_share(1).unwrap(), "not its scalar");
            scalar("share", m.1, 384, true)
        }
        "frost::commit (SSH, Ed25519 share)" | "frost::sign_share" | "frost::cosign" => {
            let m = apart(|| member!(Ed25519, curve25519_dalek::Scalar));
            let (share, other) = (&m.0, &m.2);
            let key = ed25519_blob(&public_key(&share.public, &KEY).unwrap());
            let message = Signable::parse(&git_commit(), &key).unwrap();
            // Both ways, the two shares must make a signature: `aggregate` checks it.
            let done = |commitments: &BTreeMap<u8, Vec<u8>>, mine: Vec<u8>, theirs: Vec<u8>| {
                aggregate(&share.public, &KEY, &message, commitments, &BTreeMap::from([(1, mine), (2, theirs)])).unwrap();
            };
            match path {
                "frost::sign_share" => {
                    let (nonces, mine) = apart(|| { let (n, c) = commit(share, &KEY).unwrap(); (Box::new(n), c) });
                    let theirs = apart(|| cosign(other, &KEY, &message, 1, &mine).unwrap());
                    let both = BTreeMap::from([(1, mine), (2, theirs.commitment)]);
                    let (mut nonces, mut out) = (Some(nonces), None);
                    left_by(&mut || out = Some(sign_share(share, &KEY, &message, &both, *nonces.take().unwrap()).unwrap()), None, copy);
                    done(&both, out.unwrap(), theirs.share);
                }
                "frost::cosign" => {
                    let (nonces, asked) = apart(|| { let (n, c) = commit(other, &KEY).unwrap(); (Box::new(n), c) });
                    let mut out = None;
                    left_by(&mut || out = Some(cosign(share, &KEY, &message, 2, &asked).unwrap()), None, copy);
                    let mine = out.unwrap();
                    let both = BTreeMap::from([(1, mine.commitment), (2, asked)]);
                    let theirs = sign_share(other, &KEY, &message, &both, *nonces).unwrap();
                    done(&both, mine.share, theirs);
                }
                _ => left_by(&mut || drop(black_box(commit(share, &KEY).unwrap())), None, copy),
            }
            let public = curve25519_dalek::EdwardsPoint::mul_base(&m.1).compress().to_bytes();
            assert!(public == share.public.verification_share(1).unwrap().to_bytes(), "not its scalar");
            // frost.rs's tweak: the share of the key KEY.
            let mut h = sha2::Sha512::new();
            for p in [&b"vulti/ssh-key/v1"[..], &share.public.group_public.to_bytes(), &KEY] {
                h.update((p.len() as u32).to_be_bytes());
                h.update(p);
            }
            let t = curve25519_dalek::Scalar::from_bytes_mod_order_wide(&h.finalize().into());
            let mut f = scalar("root share", m.1, 256, false);
            f.extend(scalar("key share", m.1 + t, 256, false));
            f
        }
        _ => {
            let args = apart(|| {
                let mut r = Seeded::fresh();
                Box::new((p384::PublicKey::from_secret_scalar(&p384::NonZeroScalar::generate_from_rng(&mut r)), *p256::NonZeroScalar::generate_from_rng(&mut r).as_ref(), r))
            });
            let mut m = [0; 32];
            let mut rng = args.2.clone();
            left_by(&mut || drop(black_box(VaultPublic::create(&args.0, &args.1, &mut rng).unwrap())), None, copy);
            args.2.clone().try_fill_bytes(&mut m).unwrap();
            let mut h = Sha384::new();
            for p in [&b"vulti/retire-ec/v3"[..], &m] {
                h.update((p.len() as u32).to_be_bytes());
                h.update(p);
            }
            scalar("retire key", <p384::Scalar as Reduce<p384::FieldBytes>>::reduce(&h.finalize()), 384, true)
        }
    }
}

fn keys() {
    let mut copy = vec![0u8; AREA];
    for path in KEYS {
        let (mut found, mut forms, mut most) = (BTreeMap::new(), 0, 0);
        for turn in 0..=TIMES {
            let f = key_case(path, &mut copy);
            forms = f.len();
            assert!(copy[..64].iter().all(|b| *b == 0xa5), "more than AREA");
            if turn > 0 {
                most = most.max(used(&copy));
                for f in &f {
                    for (at, n, deep) in runs(&copy, f) {
                        *found.entry((f.name.clone(), at, n, deep)).or_insert(0) += 1;
                    }
                }
            }
        }
        print(&format!("vulti-core: {path}"), forms, most, &found);
    }
}

/// New passkeys and what `register` answers, for fixed seeds.
fn passkeys() {
    let mut all = Sha256::new();
    for n in 0..200u64 {
        let mut seed = [0; 32];
        seed[..8].copy_from_slice(&n.to_be_bytes());
        let p = Passkey::create("x.com", b"user", "jo", "Jo", 5, &mut Seeded(seed, 0)).unwrap();
        let r = p.register(&[7; 32]).unwrap();
        let key = p256::ecdsa::SigningKey::from_slice(&p.private_key).unwrap();
        assert!(r.public_key_spki.ends_with(key.verifying_key().to_sec1_point(false).as_bytes()), "not its public key");
        for part in [&p.private_key, &p.credential_id, &r.attestation_object, &r.authenticator_data, &r.public_key_cose, &r.public_key_spki] {
            all.update(Sha256::digest(part));
        }
    }
    println!("Passkey::create and register: 200 seeds; digest of the outputs {}", hex::encode(all.finalize()));
}

/// The least of 15 means of 200 calls, in microseconds.
fn time(f: &mut dyn FnMut()) -> f64 {
    let one = |f: &mut dyn FnMut()| {
        let t = Instant::now();
        (0..200).for_each(|_| f());
        t.elapsed().as_secs_f64() * 1e6 / 200.0
    };
    one(f);
    (0..15).map(|_| one(f)).fold(f64::MAX, f64::min)
}

fn times() {
    let mut rng = Seeded([1; 32], 0);
    let p = Passkey::create("x.com", b"user", "jo", "Jo", 5, &mut rng).unwrap();
    println!("{} {:.1}", PATHS[0], time(&mut || drop(black_box(p.assert(&[7; 32])))));
    let (session, ..) = vault(&mut rng);
    // One seed: ML-DSA's number of tries depends on it.
    println!("{} {:.1}", PATHS[1], time(&mut || drop(black_box(session.probe_retirement(MESSAGE, &mut Seeded([2; 32], 0))))));
    println!("Passkey::create {:.1}", time(&mut || drop(black_box(Passkey::create("x.com", b"user", "jo", "Jo", 5, &mut OsRng)))));
    println!("Passkey::register {:.1}", time(&mut || drop(black_box(p.register(&[7; 32])))));
    let m = member!(Ed25519, curve25519_dalek::Scalar);
    let message = Signable::parse(&git_commit(), &ed25519_blob(&public_key(&m.0.public, &KEY).unwrap())).unwrap();
    let (_, asked) = commit(&m.2, &KEY).unwrap();
    println!("frost::commit {:.1}", time(&mut || drop(black_box(commit(&m.0, &KEY)))));
    println!("frost::cosign {:.1}", time(&mut || drop(black_box(cosign(&m.0, &KEY, &message, 2, &asked)))));
    println!("commit, then sign_share {:.1}", time(&mut || {
        let (n, c) = commit(&m.0, &KEY).unwrap();
        let both = BTreeMap::from([(1, c), (2, asked.clone())]);
        black_box(sign_share(&m.0, &KEY, &message, &both, n).unwrap());
    }));
    let id = SoftwareIdentity::generate(&mut rng);
    println!("{} {:.1}", PATHS[2], time(&mut || drop(black_box(id.sign(MESSAGE)))));
}

fn main() {
    match std::env::args().nth(1).as_deref() {
        Some("outputs") => {
            outputs();
            passkeys();
        }
        Some("keys") => keys(),
        Some("time") => times(),
        _ => residue(),
    }
}

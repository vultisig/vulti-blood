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

const MESSAGE: &[u8] = b"a message to sign";

/// Makes a case, signs under the scanner, and gives the forms to look for and
/// the digest of what came out. Every signature is verified, and is the one
/// that the crate makes with the same key.
fn case(path: &str, rng: &mut Seeded, copy: &mut [u8]) -> (Vec<Form>, [u8; 32]) {
    match path {
        "Passkey::assert" => {
            let p = Passkey::create("x.com", b"user", "jo", "Jo", 5, rng).unwrap();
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
            let id = SoftwareIdentity::generate(rng);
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
    let id = SoftwareIdentity::generate(&mut rng);
    println!("{} {:.1}", PATHS[2], time(&mut || drop(black_box(id.sign(MESSAGE)))));
}

fn main() {
    match std::env::args().nth(1).as_deref() {
        Some("outputs") => outputs(),
        Some("time") => times(),
        _ => residue(),
    }
}

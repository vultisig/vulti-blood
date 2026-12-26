//! What vulti-core leaves of an ECDSA nonce on the stack: a reconcile that
//! signs a retirement (P-384), and a passkey sign-in (P-256). Names, places
//! and lengths only.
#[allow(dead_code)]
#[path = "../../src/main.rs"]
mod look;

use look::*;
use p384::elliptic_curve::{ops::Reduce, Generate};
use rand_core::{TryCryptoRng, TryRng};
use sha2::{Digest, Sha384};
use std::collections::BTreeMap;
use std::hint::black_box;
use vulti_core::passkey::Passkey;
use vulti_core::rng::OsRng;
use vulti_core::sync::{Resolution, VaultLog};
use vulti_core::vault::{Entry, VaultPublic};

/// The system's generator; keeps the first bytes asked for: the vault's `m`.
struct First(Option<Vec<u8>>);
impl TryRng for First {
    type Error = core::convert::Infallible;
    fn try_next_u32(&mut self) -> Result<u32, Self::Error> {
        OsRng.try_next_u32()
    }
    fn try_next_u64(&mut self) -> Result<u64, Self::Error> {
        OsRng.try_next_u64()
    }
    fn try_fill_bytes(&mut self, b: &mut [u8]) -> Result<(), Self::Error> {
        OsRng.try_fill_bytes(b)?;
        self.0.get_or_insert_with(|| b.to_vec());
        Ok(())
    }
}
impl TryCryptoRng for First {}

/// vault3.rs's `p384_scalar(m, "vulti/retire-ec/v3")`, which is private.
fn retire_key(m: &[u8]) -> p384::ecdsa::SigningKey {
    let mut h = Sha384::new();
    for p in [&b"vulti/retire-ec/v3"[..], m] {
        h.update((p.len() as u32).to_be_bytes());
        h.update(p);
    }
    let s = <p384::Scalar as Reduce<p384::FieldBytes>>::reduce(&h.finalize());
    Option::<p384::NonZeroScalar>::from(p384::NonZeroScalar::new(s)).unwrap().into()
}

#[derive(Clone, Copy, PartialEq)]
enum Do {
    /// Two versions of one login, nothing else in the log.
    Plain,
    /// harness-sync's log: locked saves for a new and for a known login, too.
    Saves,
    /// That log, and the save for the known login accepted.
    Resolve,
}

fn login(pw: &str, at: u64) -> Entry {
    Entry {
        id: "a".into(), host: "x.com".into(), username: "jo".into(), password: pw.into(),
        created_at: 5, updated_at: at, ..Entry::default()
    }
}

type Found = BTreeMap<(String, usize, usize, usize), usize>;

fn add(found: &mut Found, forms: &[Form], copy: &[u8]) {
    for f in forms {
        for (at, n, deep) in runs(copy, f) {
            *found.entry((f.name.clone(), at, n, deep)).or_insert(0) += 1;
        }
    }
}

fn retirement(what: &str, op: Do, lock: bool, then: &dyn Fn(&VaultPublic, &VaultLog)) {
    let mut copy = vec![0u8; AREA];
    let (mut found, mut forms, mut most) = (Found::new(), 0, 0);
    for turn in 0..=TIMES {
        let mut rng = First(None);
        let group = p384::PublicKey::from_secret_scalar(&p384::NonZeroScalar::generate());
        let k = *p256::NonZeroScalar::generate().as_ref();
        let (vault, session) = VaultPublic::create(&group, &k, &mut rng).unwrap();
        let mut log = VaultLog::default();
        for e in [login("one", 8), login("two", 9)] {
            log.add(&session.seal_entry(&vault, &e, &mut OsRng).unwrap());
        }
        let mut held = String::new();
        if op != Do::Plain {
            let new = Entry { id: "s".into(), host: "new.org".into(), ..login("three", 9) };
            log.add(&vault.seal_entry(&new, &mut OsRng).unwrap());
            let save = vault.seal_entry(&Entry { id: "t".into(), ..login("four", 9) }, &mut OsRng).unwrap();
            log.add(&save);
            held = hex::encode(sha2::Sha256::digest(&save));
            log.add(b"junk");
        }
        let mut session = Some(session);
        left_by(
            &mut || {
                let s = session.take().unwrap();
                if op == Do::Resolve {
                    let to = Resolution::Update { entry_id: "a".into() };
                    black_box(s.resolve(&vault, &mut log, &held, to, 20, &mut OsRng)).unwrap();
                } else {
                    black_box(s.reconcile(&vault, &mut log, 20, &mut OsRng)).unwrap();
                }
                if lock {
                    drop(s);
                } else {
                    std::mem::forget(s);
                }
                then(&vault, &log);
            },
            None,
            &mut copy,
        );
        let key = retire_key(&rng.0.unwrap());
        assert!(p384::PublicKey::from(key.verifying_key()) == vault.retire_ec, "not the vault's key");
        // What it signed, from the log; and that it is this key's signature.
        let v = serde_json::to_value(&log).unwrap();
        let batches = v["batches"].as_object().unwrap();
        assert_eq!(batches.len(), 1);
        let b = batches.values().next().unwrap();
        let ids: Vec<String> = serde_json::from_value(b["ids"].clone()).unwrap();
        let mut message = b"vulti/retire-batch/v3".to_vec();
        message.extend((ids.len() as u32).to_be_bytes());
        for id in &ids {
            message.extend((id.len() as u32).to_be_bytes());
            message.extend(id.as_bytes());
        }
        use p384::ecdsa::signature::Signer;
        let again: p384::ecdsa::Signature = key.sign(&message);
        assert!(hex::encode(again.to_der().as_bytes()) == b["ec"].as_str().unwrap(), "another signature");
        let c = NistP384::case_of(key, &message);
        forms = c.forms.len();
        if turn > 0 {
            most = most.max(used(&copy));
            add(&mut found, &c.forms, &copy);
        }
    }
    print(what, forms, most, &found);
}

#[inline(never)]
fn apart(p: &Passkey) -> vulti_core::passkey::Assertion {
    p.assert(&[7; 32]).unwrap()
}

#[derive(Clone, Copy, PartialEq)]
enum Wipe {
    No,
    Same,
    Apart,
}

fn passkey(what: &str, wipe: Wipe) {
    let mut copy = vec![0u8; AREA];
    let (mut found, mut forms, mut most) = (Found::new(), 0, 0);
    for turn in 0..=TIMES {
        // Made on another thread, and its key read after the run. Read here before
        // it, as this did at first, limbs of the scanner's own copy stay in
        // registers, which the call saves on the stack: 8 bytes of the key that the
        // core never left (reports/crypto/rust-nonce-residue.md, "Key bytes on arm64").
        let p = std::thread::spawn(|| Passkey::create("x.com", b"user", "jo", "Jo", 5, &mut OsRng).unwrap()).join().unwrap();
        let private = p.private_key.clone();
        let (mut p, mut out) = (Some(p), None);
        left_by(
            &mut || {
                let p = p.take().unwrap();
                out = Some(if wipe == Wipe::Apart { apart(&p) } else { black_box(p.assert(&[7; 32])).unwrap() });
                drop(p);
                if wipe != Wipe::No {
                    zeroize::zeroize_stack::<{ 16 * 1024 }>();
                }
            },
            None,
            &mut copy,
        );
        let out = out.unwrap();
        let key = p256::ecdsa::SigningKey::from_slice(&private).unwrap();
        let mut message = out.authenticator_data.clone();
        message.extend([7; 32]);
        use p256::ecdsa::signature::Signer;
        let again: p256::ecdsa::Signature = key.sign(&message);
        assert!(again.to_der().as_bytes() == out.signature, "another signature");
        let c = NistP256::case_of(key, &message);
        forms = c.forms.len();
        if turn > 0 {
            most = most.max(used(&copy));
            add(&mut found, &c.forms, &copy);
        }
    }
    print(what, forms, most, &found);
}

fn main() {
    println!("The same search finds a bare signature's, in this program:");
    NistP384::signing();
    let none = |_: &VaultPublic, _: &VaultLog| ();
    let json = |_: &VaultPublic, log: &VaultLog| {
        black_box(serde_json::to_vec(log).unwrap());
    };
    let save = |v: &VaultPublic, _: &VaultLog| {
        black_box(v.seal_entry(&login("five", 30), &mut OsRng).unwrap());
    };
    for (op, name) in [
        (Do::Plain, "reconcile, two versions of a login"),
        (Do::Saves, "reconcile, locked saves too"),
        (Do::Resolve, "resolve, a locked save accepted"),
    ] {
        retirement(&format!("vulti-core: {name}; session still open"), op, false, &none);
        retirement(&format!("vulti-core: {name}; then locked"), op, true, &none);
        retirement(&format!("vulti-core: {name}; locked, the log written as JSON"), op, true, &json);
        retirement(&format!("vulti-core: {name}; locked, then a login saved"), op, true, &save);
    }
    retirement("control, vulti-core: resolve, locked, 192 KiB overwritten", Do::Resolve, true, &|_, _| {
        zeroize::zeroize_stack::<{ 192 * 1024 }>();
    });
    passkey("vulti-core: Passkey::assert, then the passkey dropped", Wipe::No);
    passkey("vulti-core: the same, zeroize_stack::<16 KiB> after an assert that may be inlined", Wipe::Same);
    passkey("vulti-core: the same, the assert in a function never inlined", Wipe::Apart);
}

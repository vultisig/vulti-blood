//! Logs as devices have them, and as no device should: from a pool of sealed
//! blobs and of batches signed by the vault's own retire key.

use crate::{gen, up, Rng, Vault};
use p384::ecdsa::signature::Signer;
use serde_json::json;
use sha2::{Digest, Sha256};
use std::collections::{BTreeMap, BTreeSet};
use vulti_core::sync::{Batch, Delta, VaultLog};
use vulti_core::vault::Entry;

pub fn id_of(blob: &[u8]) -> String {
    hex::encode(Sha256::digest(blob))
}

/// serde's JSON of a summary, a delta, a log.
pub fn to_json(x: &impl serde::Serialize) -> Vec<u8> {
    serde_json::to_vec(x).unwrap()
}

/// `Batch::message`.
pub fn message(ids: &[String]) -> Vec<u8> {
    let mut m = b"vulti/retire-batch/v3".to_vec();
    m.extend((ids.len() as u32).to_be_bytes());
    for id in ids {
        m.extend((id.len() as u32).to_be_bytes());
        m.extend(id.as_bytes());
    }
    m
}

/// A batch of `ids`, in the order given, signed as `sign_retirement` signs.
pub fn sign(keys: &up::Keys, ids: Vec<String>, rng: &mut Rng) -> (String, Batch) {
    let m = message(&ids);
    let ec: p384::ecdsa::Signature = p384::ecdsa::SigningKey::from_slice(keys.retire_ec()).unwrap().sign(&m);
    let pq = keys.retire_pq().sign_in(b"vulti/retire/v3", &m, rng).unwrap();
    (id_of(&m), Batch { ids, ec: hex::encode(ec.to_der().as_bytes()), pq: hex::encode(pq.as_slice()) })
}

pub struct Pool {
    /// Sealed records and junk, by nothing but their place.
    pub blobs: Vec<Vec<u8>>,
    pub ids: Vec<String>,
    /// Batches of the vault, by id; some list ids out of order or twice.
    pub batches: Vec<(String, Batch)>,
    /// Two batches of more ids than one should list, and one just full.
    pub huge: Vec<(String, Batch)>,
    /// A batch another vault signed.
    pub foreign: (String, Batch),
}

impl Pool {
    pub fn new(v: &Vault, other: &Vault, r: &mut Rng) -> Self {
        let mut blobs: Vec<Vec<u8>> = (0..70)
            .map(|_| {
                let n = r.below(60) as usize;
                r.bytes(n)
            })
            .collect();
        for i in 0..6 {
            let e = Entry { totp: None, ..gen::entry(r) };
            blobs.push(if i < 3 { v.session.seal_entry(&v.public, &e, r).unwrap() } else { v.public.seal_entry(&e, r).unwrap() });
        }
        blobs.sort();
        blobs.dedup();
        let ids: Vec<String> = blobs.iter().map(|b| id_of(b)).collect();
        let mut batches = Vec::new();
        for i in 0..48 {
            let mut some: Vec<String> = (0..1 + r.below(9)).map(|_| r.pick(&ids).clone()).collect();
            // As a session signs them; or in no order, with some twice.
            if i % 6 != 0 {
                some.sort();
                some.dedup();
            }
            batches.push(sign(&v.keys, some, r));
        }
        batches.push(sign(&v.keys, vec![], r));
        batches.push(sign(&v.keys, vec!["not an id".into(), "\u{e9}\"\n".into()], r));
        let huge = [1024, 1025, 1100]
            .map(|n| {
                let mut all: BTreeSet<String> = (0..30).map(|_| r.pick(&ids).clone()).collect();
                while all.len() < n {
                    all.insert(hex::encode(r.bytes(32)));
                }
                sign(&v.keys, all.into_iter().collect(), r)
            })
            .into();
        let foreign = sign(&other.keys, vec![ids[0].clone(), ids[1].clone()], r);
        Pool { blobs, ids, batches, huge, foreign }
    }
}

/// What a log or a delta holds, open to be made wrong.
#[derive(Clone, Default)]
pub struct Parts {
    pub records: BTreeMap<String, String>,
    pub retired: BTreeMap<String, String>,
    pub batches: BTreeMap<String, Batch>,
}

impl Parts {
    pub fn log_json(&self) -> Vec<u8> {
        serde_json::to_vec(&json!({"records": self.records, "retired": self.retired, "batches": self.batches})).unwrap()
    }

    pub fn log(&self) -> VaultLog {
        serde_json::from_slice(&self.log_json()).unwrap()
    }

    pub fn delta(&self, r: &mut Rng) -> Delta {
        let mut records: Vec<String> = self.records.values().cloned().collect();
        if r.one_in(3) && !records.is_empty() {
            let at = r.below(records.len() as u64) as usize;
            records.rotate_left(at);
            records.push(records[0].clone());
        }
        Delta { records, retired: self.retired.clone(), batches: self.batches.clone() }
    }
}

/// `hex` in capitals, in part.
fn capitals(r: &mut Rng, s: &str) -> String {
    s.chars().map(|c| if r.one_in(2) { c.to_ascii_uppercase() } else { c }).collect()
}

/// A batch changed so that it proves nothing, or is no batch.
pub fn spoil(r: &mut Rng, b: &mut Batch) {
    let flip = |r: &mut Rng, s: &mut String| {
        if !s.is_empty() {
            let at = r.below(s.len() as u64) as usize;
            let c = *r.pick(&["0", "1", "7", "a", "f", "F", "g", "é"]);
            if s.is_char_boundary(at) && s.is_char_boundary(at + 1) {
                s.replace_range(at..at + 1, c);
            }
        }
    };
    match r.below(12) {
        0 | 1 => flip(r, &mut b.ec),
        2 | 3 => flip(r, &mut b.pq),
        4 => b.ec = capitals(r, &b.ec),
        5 => b.pq = capitals(r, &b.pq),
        6 => {
            b.pq.truncate(b.pq.len().saturating_sub(1 + r.below(3) as usize));
        }
        7 => b.ec.push_str("00"),
        8 => b.ec = String::new(),
        9 => b.pq.push_str(r.pick(&["0", "00"])),
        10 => {
            b.ids.pop();
        }
        _ => b.ids.reverse(),
    }
}

/// A log over the pool; `wrong`: how often, in 100, a thing in it is not as
/// it should be.
pub fn parts(r: &mut Rng, p: &Pool, wrong: u64) -> Parts {
    let mut out = Parts::default();
    let off = |r: &mut Rng| r.below(100) < wrong;
    let most = *r.pick(&[0, 1, 4, 30, 70]);
    for _ in 0..r.below(most + 1) {
        let i = r.below(p.blobs.len() as u64) as usize;
        let mut blob = hex::encode(&p.blobs[i]);
        let mut id = p.ids[i].clone();
        if off(r) {
            match r.below(6) {
                0 => id = r.pick(&p.ids).clone(),
                1 => id = gen::text(r),
                2 => blob = capitals(r, &blob),
                3 => blob = gen::text(r),
                4 => blob.push('0'),
                _ => id = capitals(r, &id),
            }
        }
        out.records.insert(id, blob);
    }
    let many = *r.pick(&[0, 1, 1, 3, 6, 45]);
    let mut named: Vec<(String, Batch)> = (0..many).map(|_| r.pick(&p.batches).clone()).collect();
    if r.one_in(12) {
        named.push(r.pick(&p.huge).clone());
    }
    if off(r) {
        named.push(p.foreign.clone());
    }
    for (mut b, mut batch) in named {
        if off(r) && r.one_in(2) {
            // Filed, and named by its retirements, by another's id.
            b = r.pick(&p.batches).0.clone();
        }
        for id in &batch.ids {
            if r.one_in(12) {
                continue;
            }
            out.retired.insert(id.clone(), format!("b:{b}"));
            if !r.one_in(20) {
                out.records.remove(id);
            }
        }
        if off(r) {
            spoil(r, &mut batch);
        }
        if off(r) && r.one_in(3) {
            b = gen::text(r);
        }
        if !off(r) {
            out.batches.insert(b, batch);
        }
    }
    if off(r) {
        // A retirement of something else: a batch that does not list it, no
        // batch, or no such form.
        let b = r.pick(&p.batches).0.clone();
        let v = match r.below(5) {
            0 => b,
            1 => gen::text(r),
            2 => "b:".into(),
            3 => format!("B:{b}"),
            _ => format!("b:{b}"),
        };
        let id = if r.one_in(2) { r.pick(&p.ids).clone() } else { gen::text(r) };
        out.retired.insert(id, v);
    }
    out
}

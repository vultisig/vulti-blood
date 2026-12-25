//! Random vaults' shares, bodies, passphrases and damaged texts.

use curve25519_dalek::{EdwardsPoint, Scalar as Ed};
use p384::elliptic_curve::PrimeField;
use serde_json::{json, Map, Value};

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
        out.chunks_mut(8).for_each(|c| c.copy_from_slice(&self.next().to_le_bytes()[..c.len()]));
        out
    }

    pub fn array<const N: usize>(&mut self) -> [u8; N] {
        self.bytes(N).try_into().unwrap()
    }
}

/// One share of a family: what a body holds, and its JSON.
pub struct Member {
    pub id: u8,
    pub x: p384::Scalar,
    pub k: p256::Scalar,
    pub root: Option<Ed>,
    pub json: Value,
}

impl Member {
    pub fn body(&self, epoch: u32) -> Vec<u8> {
        let root = self.root.map_or([0; 32], |s| s.to_bytes());
        [&epoch.to_be_bytes()[..], &self.x.to_repr(), &self.k.to_repr(), &root].concat()
    }

    pub fn text(&self) -> Vec<u8> {
        serde_json::to_vec(&self.json).unwrap()
    }
}

/// The shares of one vault at one epoch, dealt here in the open: a line on
/// P-384, and one on Ed25519 when it has a signing root.
pub struct Family {
    pub epoch: u32,
    /// The threshold key, compressed.
    pub group: Vec<u8>,
    pub members: Vec<Member>,
}

fn p384_scalar(r: &mut Rng) -> p384::Scalar {
    loop {
        if let Some(s) = Option::from(p384::Scalar::from_repr(r.array::<48>().into())) {
            return s;
        }
    }
}

fn p256_scalar(r: &mut Rng) -> p256::Scalar {
    loop {
        if let Some(s) = Option::from(p256::Scalar::from_repr(r.array::<32>().into())) {
            return s;
        }
    }
}

fn key(s: p384::Scalar) -> p384::PublicKey {
    p384::PublicKey::from_affine((p384::ProjectivePoint::GENERATOR * s).to_affine()).unwrap()
}

fn ed_point(s: &Ed) -> Value {
    hex::encode(EdwardsPoint::mul_base(s).compress().to_bytes()).into()
}

impl Family {
    pub fn new(r: &mut Rng) -> Self {
        let ids: &[u8] = *r.pick(&[&[1, 2, 3, 4][..], &[1, 2, 4], &[1, 4, 5], &[1, 4, 5], &[1, 2, 3], &[2, 4, 5, 9]]);
        let epoch = if r.one_in(3) { r.next() as u32 } else { r.below(3) as u32 };
        let (s, a) = (p384_scalar(r), p384_scalar(r));
        let root = (!r.one_in(3)).then(|| (Ed::from_bytes_mod_order(r.array()), Ed::from_bytes_mod_order(r.array())));
        let on = |id: u8| s + a * p384::Scalar::from(id as u64);
        let root_on = |id: u8| root.map(|(s, a)| s + a * Ed::from(id as u64));
        let shown: Map<String, Value> = ids.iter().map(|&i| (i.to_string(), serde_json::to_value(key(on(i))).unwrap())).collect();
        let mut public = json!({"epoch": epoch, "threshold": 2, "group_public": key(s), "verification_shares": shown});
        if r.one_in(4) {
            public["cosigners"] = json!({"6": key(on(6))});
        }
        let root_public = root.map(|(s, _)| {
            let shown: Map<String, Value> = ids.iter().map(|&i| (i.to_string(), ed_point(&root_on(i).unwrap()))).collect();
            json!({"epoch": epoch, "threshold": 2, "group_public": ed_point(&s), "verification_shares": shown})
        });
        let members = (1..=5)
            .map(|id| {
                let (x, k) = (on(id), p256_scalar(r));
                let mut json = json!({"id": id, "secret": x, "public": public, "pq": k});
                if let Some(p) = &root_public {
                    json["sign"] = json!({"id": id, "secret": root_on(id).unwrap(), "public": p});
                }
                Member { id, x, k, root: root_on(id), json }
            })
            .collect();
        use p384::elliptic_curve::sec1::ToSec1Point;
        Family { epoch, group: key(s).to_sec1_point(true).as_bytes().to_vec(), members }
    }

    pub fn member(&self, id: u8) -> &Member {
        &self.members[id as usize - 1]
    }
}

pub fn families(r: &mut Rng) -> Vec<Family> {
    (0..24).map(|_| Family::new(r)).collect()
}

/// `json` as a caller may have it: another id, no share of k, no signing
/// root, another root's, a sealed key beside it.
pub fn changed(r: &mut Rng, all: &[Family], json: &Value) -> Value {
    let mut j = json.clone();
    match r.below(12) {
        0 => j["id"] = r.below(8).into(),
        1 => {
            j.as_object_mut().unwrap().remove("pq");
        }
        2 => {
            j.as_object_mut().unwrap().remove("sign");
        }
        3 => {
            let other = r.pick(all).member(1).json.clone();
            if !other["sign"].is_null() {
                j["sign"] = other["sign"].clone();
            }
        }
        4 => j["public"]["epoch"] = r.below(4).into(),
        5 => {
            j["public"]["verification_shares"].as_object_mut().unwrap().remove(*r.pick(&["4", "5"]));
        }
        6 if !j["sign"].is_null() => {
            j["sign"]["public"]["verification_shares"].as_object_mut().unwrap().remove(*r.pick(&["4", "5"]));
        }
        7 => {
            // The same point under both ids, and the two the other way round.
            let v = j["public"]["verification_shares"].as_object_mut().unwrap();
            let (four, five) = (v.get("4").cloned(), v.get("5").cloned());
            if let Some(f) = four.clone() {
                v.insert("5".into(), f);
            }
            if let (Some(f), true) = (five, r.one_in(2)) {
                v.insert("4".into(), f);
            }
        }
        _ => {}
    }
    j
}

/// A body: a member's, or one no honest device writes. Its scalars are at the
/// ends of their ranges, or past them.
pub fn body(r: &mut Rng, m: &Member, epoch: u32) -> Vec<u8> {
    let mut b = m.body(epoch);
    let n384 = hex::decode("ffffffffffffffffffffffffffffffffffffffffffffffffc7634d81f4372ddf581a0db248b0a77aecec196accc52973").unwrap();
    let n256 = hex::decode("ffffffff00000000ffffffffffffffffbce6faada7179e84f3b9cac2fc632551").unwrap();
    let l = hex::decode("edd3f55c1a631258d69cf7a2def9de1400000000000000000000000000000010").unwrap();
    if r.one_in(3) {
        for _ in 0..1 + r.below(2) {
            let (at, order, big) = *r.pick(&[(4, &n384, true), (52, &n256, true), (84, &l, false)]);
            let mut v = order.clone();
            let last = if big { v.len() - 1 } else { 0 };
            match r.below(6) {
                0 => v[last] -= 1,
                1 => v[last] += 1,
                2 => v.fill(0),
                3 => v.fill(0xff),
                4 => {
                    v.fill(0);
                    v[last] = 1;
                }
                _ => {}
            }
            b[at..at + v.len()].copy_from_slice(&v);
        }
    }
    if r.one_in(8) {
        b[84..].fill(0);
        if r.one_in(3) {
            b[84 + r.below(32) as usize] = 1;
        }
    }
    b
}

const SPACE: [char; 12] = [' ', '\t', '\n', '\r', '\u{b}', '\u{85}', '\u{a0}', '\u{1680}', '\u{2009}', '\u{2028}', '\u{3000}', '\u{200b}'];

/// White space, and what looks like it.
pub fn space(r: &mut Rng) -> String {
    let n = if r.one_in(3) { r.below(4) } else { 0 };
    (0..n).map(|_| *r.pick(&SPACE)).collect()
}

/// A passphrase: long enough or `short` of it by a character or more, with
/// characters of every length, some past the 64 bytes HMAC takes whole.
pub fn passphrase(r: &mut Rng, short: bool) -> String {
    let n = match (short, r.below(6)) {
        (true, _) => r.below(8),
        (_, 0) => 8,
        (_, 1) => 60 + r.below(10),
        (_, 2) => 100 + r.below(100),
        _ => 8 + r.below(20),
    };
    let plain = r.one_in(2);
    let s: String = (0..n)
        .map(|_| if plain { char::from(33 + r.below(94) as u8) } else { *r.pick(&['a', 'é', 'ß', '中', '€', '😀', '\u{301}', ' ', '-']) })
        .collect();
    space(r) + &s + &space(r)
}

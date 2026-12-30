//! What the cases are made of: SSH bytes, good and spoilt, and test roots.
//! Every root is dealt here from the case's own generator: no key is
//! anybody's.
use crate::run::Rng;
use crate::*;
use curve25519_dalek::edwards::CompressedEdwardsY;
use curve25519_dalek::{EdwardsPoint, Scalar};

pub fn put(out: &mut Vec<u8>, s: &[u8]) {
    out.extend_from_slice(&(s.len() as u32).to_be_bytes());
    out.extend_from_slice(s);
}

/// A sign-in's fields, each as good bytes until a case spoils one.
pub struct Login {
    pub session: Vec<u8>,
    pub message: u8,
    pub user: Vec<u8>,
    pub service: Vec<u8>,
    pub method: Vec<u8>,
    pub flag: u8,
    pub kind: Vec<u8>,
    pub key: Vec<u8>,
    pub host: Option<Vec<u8>>,
}

pub const HOST_BOUND: &[u8] = b"publickey-hostbound-v00@openssh.com";

impl Login {
    pub fn new(user: &[u8], kind: &str, key: &[u8]) -> Self {
        Login {
            session: vec![7; 32],
            message: 50,
            user: user.to_vec(),
            service: b"ssh-connection".to_vec(),
            method: b"publickey".to_vec(),
            flag: 1,
            kind: kind.into(),
            key: key.to_vec(),
            host: None,
        }
    }

    pub fn bytes(&self) -> Vec<u8> {
        let mut d = Vec::new();
        put(&mut d, &self.session);
        d.push(self.message);
        put(&mut d, &self.user);
        put(&mut d, &self.service);
        put(&mut d, &self.method);
        d.push(self.flag);
        put(&mut d, &self.kind);
        put(&mut d, &self.key);
        if let Some(h) = &self.host {
            put(&mut d, h);
        }
        d
    }
}

pub fn sshsig(namespace: &[u8], reserved: &[u8], hash: &[u8], digest: &[u8]) -> Vec<u8> {
    let mut d = b"SSHSIG".to_vec();
    for s in [namespace, reserved, hash, digest] {
        put(&mut d, s);
    }
    d
}

/// The first and last of each range of `hidden`, and one past each; the
/// edges of the control and white-space classes; ordinary letters.
const EDGES: &[u32] = &[
    0x00, 0x08, 0x09, 0x0d, 0x0e, 0x1f, 0x20, 0x21, 0x7e, 0x7f, 0x80, 0x85, 0x9f, 0xa0, 0xa1, 0xac, 0xad, 0xae, 0x34e,
    0x34f, 0x350, 0x61b, 0x61c, 0x61d, 0x115e, 0x115f, 0x1160, 0x1161, 0x167f, 0x1680, 0x1681, 0x17b3, 0x17b4, 0x17b5,
    0x17b6, 0x180a, 0x180b, 0x180f, 0x1810, 0x1fff, 0x2000, 0x200a, 0x200b, 0x200f, 0x2010, 0x2027, 0x2028, 0x2029,
    0x202a, 0x202e, 0x202f, 0x2030, 0x205e, 0x205f, 0x2060, 0x206f, 0x2070, 0x2fff, 0x3000, 0x3001, 0x3163, 0x3164,
    0x3165, 0xfdff, 0xfe00, 0xfe0f, 0xfe10, 0xfefe, 0xfeff, 0xff00, 0xff9f, 0xffa0, 0xffa1, 0xffef, 0xfff0, 0xfffb,
    0xfffc, 0x1bc9f, 0x1bca0, 0x1bca3, 0x1bca4, 0x1d172, 0x1d173, 0x1d17a, 0x1d17b, 0xdffff, 0xe0000, 0xe0fff, 0xe1000,
    0x10ffff, 0xd7ff, 0xe000, 0x7ff, 0x800, 0xffff, 0x10000,
];

pub fn letter(rng: &mut Rng) -> char {
    match rng.upto(9) {
        0 => char::from_u32(*rng.pick(EDGES)).unwrap(),
        1 => char::from_u32(rng.upto(0x10ffff) as u32).unwrap_or('x'),
        _ => (b'a' + rng.upto(25) as u8) as char,
    }
}

/// Text of 0..=max letters, some strange when `strange`.
pub fn text(rng: &mut Rng, max: u64, strange: bool) -> String {
    let n = rng.upto(max);
    (0..n).map(|_| if strange { letter(rng) } else { (b'a' + rng.upto(25) as u8) as char }).collect()
}

/// One small damage to `b`.
pub fn damage(rng: &mut Rng, b: &mut Vec<u8>) {
    let n = b.len() as u64;
    match rng.upto(6) {
        0 if n > 0 => {
            let at = rng.upto(n - 1) as usize;
            b[at] ^= 1 << rng.upto(7);
        }
        1 if n > 0 => {
            let at = rng.upto(n - 1) as usize;
            b[at] = rng.upto(255) as u8;
        }
        2 => b.truncate(rng.upto(n) as usize),
        3 => {
            let more = rng.some(8);
            b.extend(more);
        }
        4 if n > 0 => {
            b.remove(rng.upto(n - 1) as usize);
        }
        5 => {
            let (at, c) = (rng.upto(n) as usize, rng.upto(255) as u8);
            b.insert(at, c);
        }
        _ => b.push(0),
    }
}

/// An ECDSA public key, X9.63 uncompressed.
pub fn p256_point(rng: &mut Rng) -> Vec<u8> {
    use p256::elliptic_curve::sec1::ToSec1Point;
    let k = p256::Scalar::from(rng.u64() | 1);
    let p = p256::PublicKey::from_affine((p256::ProjectivePoint::GENERATOR * k).to_affine()).unwrap();
    p.to_sec1_point(false).as_bytes().to_vec()
}

/// A key's blob, of either kind, with its type.
pub fn any_key(rng: &mut Rng) -> (&'static str, Vec<u8>) {
    if rng.one_in(5) {
        (vulti_core::ssh::ECDSA_P256, rust::ecdsa_blob(&p256_point(rng)).unwrap())
    } else {
        (vulti_core::ssh::ED25519, rust::ed25519_blob(&rng.array()).unwrap())
    }
}

/// Something Vulti may sign with the key `blob`: a sign-in that names it,
/// or a signature.
pub fn signable_data(rng: &mut Rng, kind: &str, blob: &[u8]) -> Vec<u8> {
    if rng.one_in(3) {
        let (hash, n): (&[u8], usize) = if rng.one_in(2) { (b"sha256", 32) } else { (b"sha512", 64) };
        let name: &[u8] = *rng.pick(&[&b"git"[..], b"file", b"x"]);
        return sshsig(name, b"", hash, &rng.bytes(n));
    }
    let mut user = text(rng, 20, false);
    user.push('u');
    let mut l = Login::new(user.as_bytes(), kind, blob);
    let n = 16 + rng.upto(48) as usize;
    l.session = rng.bytes(n);
    if rng.one_in(3) {
        l.method = HOST_BOUND.to_vec();
        l.host = Some(rng.some(60));
    }
    l.bytes()
}

// ------------------------------------------------------------------ roots

pub fn scalar(rng: &mut Rng) -> Scalar {
    Scalar::from_bytes_mod_order_wide(&rng.array())
}

pub fn point(s: &Scalar) -> [u8; 32] {
    EdwardsPoint::mul_base(s).compress().to_bytes()
}

/// A root and its polynomial (constant first).
pub struct Root {
    pub coeffs: Vec<Scalar>,
    pub public: Pub,
}

impl Root {
    fn at(&self, id: u8) -> Scalar {
        eval(&self.coeffs, id)
    }
    pub fn share(&self, id: u8) -> Share {
        Share { id, secret: self.at(id).to_bytes(), public: self.public.clone() }
    }
}

fn eval(coeffs: &[Scalar], id: u8) -> Scalar {
    coeffs.iter().rev().fold(Scalar::ZERO, |acc, c| acc * Scalar::from(id) + c)
}

/// Members with ids of their own, 1 to 255, in random order.
pub fn ids(rng: &mut Rng, n: usize) -> Vec<u8> {
    let small = !rng.one_in(4);
    let mut out: Vec<u8> = Vec::new();
    while out.len() < n {
        let id = if small { 1 + rng.upto(n as u64 + 1) as u8 } else { 1 + rng.upto(254) as u8 };
        if !out.contains(&id) {
            out.push(id);
        }
    }
    out
}

pub fn deal(rng: &mut Rng, threshold: u8, members: &[u8]) -> Root {
    let coeffs: Vec<Scalar> = (0..threshold.max(1)).map(|_| scalar(rng)).collect();
    let cosigners = if rng.one_in(4) { vec![(200, point(&scalar(rng)))] } else { vec![] };
    let public = Pub {
        epoch: rng.upto(u32::MAX as u64) as u32,
        threshold,
        group: point(&coeffs[0]),
        members: members.iter().map(|&m| (m, point(&eval(&coeffs, m)))).collect(),
        cosigners,
    };
    Root { coeffs, public }
}

/// t = H("vulti/ssh-key/v1", R, key id), written again for the cases that
/// need a share the tweak cancels.
pub fn tweak(root: &[u8; 32], key_id: &[u8]) -> Scalar {
    use sha2::{Digest, Sha512};
    let mut h = Sha512::new();
    for part in [&b"vulti/ssh-key/v1"[..], root, key_id] {
        h.update((part.len() as u32).to_be_bytes());
        h.update(part);
    }
    Scalar::from_bytes_mod_order_wide(&h.finalize().into())
}

/// 32 bytes that are not a group element frost takes, or a strange one.
pub fn odd_point(rng: &mut Rng) -> [u8; 32] {
    let mut b = [0u8; 32];
    match rng.upto(6) {
        // The identity; with the sign bit; y = p + 1, the identity again.
        0 => b[0] = 1,
        1 => {
            b[0] = 1;
            b[31] = 0x80;
        }
        2 => {
            b = [0xff; 32];
            b[0] = 0xee;
            b[31] = 0x7f;
        }
        // y = 0: a point of order 4.
        3 => {}
        // A good point plus one of order 4.
        4 => {
            let four = CompressedEdwardsY([0; 32]).decompress().unwrap();
            b = (EdwardsPoint::mul_base(&scalar(rng)) + four).compress().to_bytes();
        }
        5 => b = [0xff; 32],
        _ => b = rng.array(),
    }
    b
}

/// 32 bytes at or over l, or at an edge below.
pub fn odd_scalar(rng: &mut Rng) -> [u8; 32] {
    let mut l = (-Scalar::ONE).to_bytes();
    match rng.upto(4) {
        0 => {} // l - 1: the last that is one
        1 => l[0] += 1,
        2 => l[0] += 2,
        3 => l = [0xff; 32],
        _ => l = [0; 32],
    }
    l
}

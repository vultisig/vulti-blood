//! EXPERIMENT (reports/crypto/frost.md). Two sides of the same operations:
//! [`blood`], the functions blood/frost exports, and [`rust`], the crates
//! Vulti's core calls (curve25519-dalek 5.1.0, frost-ed25519 3.0.0,
//! ed25519-dalek 3.0.0), in the shapes it calls them.
//!
//! Nothing here prints a share, a nonce or a key: a failing case is named
//! by its seed and number, which replay it.

pub const YES: i64 = 1;
pub const NO: i64 = 2;
pub const BAD_ARG: i64 = -101;
pub const BAD_IDENTIFIER: i64 = -201;
pub const BAD_SCALAR: i64 = -202;
pub const BAD_POINT: i64 = -203;
pub const TOO_FEW_COMMITMENTS: i64 = -204;
pub const MISSING_COMMITMENT: i64 = -205;
pub const INCORRECT_COMMITMENT: i64 = -206;
pub const DUPLICATE: i64 = -207;
pub const UNKNOWN_IDENTIFIER: i64 = -208;
pub const TOO_FEW_SHARES: i64 = -209;
pub const IDENTITY_COMMITMENT: i64 = -210;
pub const INVALID_SIGNATURE: i64 = -211;
/// A code no side gives for a case the tests compare.
pub const OTHER: i64 = -299;
/// Not a code of the library: the call trapped.
pub const TRAPPED: i64 = -999;

/// The share of signer `id` is wrong.
pub fn invalid_share(id: u16) -> i64 {
    -100000 - id as i64
}

/// A signer and its commitment (hiding ‖ binding).
pub type Signer = (u16, [u8; 64]);
/// A signer and its signature share, or its verifying share.
pub type Entry = (u16, [u8; 32]);

/// A member's part of a key, as bytes.
#[derive(Clone)]
pub struct Member {
    pub id: u16,
    pub secret: [u8; 32],
    pub verifying_share: [u8; 32],
}

/// A generator whose every output follows from the seed (splitmix64).
pub struct Rng(pub u64);

impl Rng {
    pub fn next(&mut self) -> u64 {
        self.0 = self.0.wrapping_add(0x9e3779b97f4a7c15);
        let mut z = self.0;
        z = (z ^ (z >> 30)).wrapping_mul(0xbf58476d1ce4e5b9);
        z = (z ^ (z >> 27)).wrapping_mul(0x94d049bb133111eb);
        z ^ (z >> 31)
    }
    pub fn below(&mut self, n: u64) -> u64 {
        self.next() % n
    }
    pub fn fill(&mut self, out: &mut [u8]) {
        for c in out.chunks_mut(8) {
            let b = self.next().to_le_bytes();
            c.copy_from_slice(&b[..c.len()]);
        }
    }
    pub fn bytes<const N: usize>(&mut self) -> [u8; N] {
        let mut b = [0u8; N];
        self.fill(&mut b);
        b
    }
}

impl frost_ed25519::rand_core::RngCore for Rng {
    fn next_u32(&mut self) -> u32 {
        self.next() as u32
    }
    fn next_u64(&mut self) -> u64 {
        self.next()
    }
    fn fill_bytes(&mut self, dst: &mut [u8]) {
        self.fill(dst)
    }
    fn try_fill_bytes(&mut self, dst: &mut [u8]) -> Result<(), frost_ed25519::rand_core::Error> {
        self.fill(dst);
        Ok(())
    }
}

/// Only so that frost-ed25519 takes it: this is a test generator.
impl frost_ed25519::rand_core::CryptoRng for Rng {}

pub fn pack_signers(s: &[Signer]) -> Vec<u8> {
    let mut v = Vec::with_capacity(s.len() * 66);
    for (id, c) in s {
        v.extend_from_slice(&id.to_le_bytes());
        v.extend_from_slice(c);
    }
    v
}

pub fn pack_entries(s: &[Entry]) -> Vec<u8> {
    let mut v = Vec::with_capacity(s.len() * 34);
    for (id, c) in s {
        v.extend_from_slice(&id.to_le_bytes());
        v.extend_from_slice(c);
    }
    v
}

pub mod blood {
    use super::*;

    extern "C" {
        fn vf_fe(op: u32, a: *const u8, al: usize, b: *const u8, bl: usize, o: *mut u8, ol: usize) -> i64;
        fn vf_sc(op: u32, a: *const u8, al: usize, b: *const u8, bl: usize, o: *mut u8, ol: usize) -> i64;
        fn vf_pt(
            op: u32, a: *const u8, al: usize, b: *const u8, bl: usize, s: *const u8, sl: usize,
            o: *mut u8, ol: usize,
        ) -> i64;
        fn vf_ed_verify(k: *const u8, kl: usize, m: *const u8, ml: usize, s: *const u8, sl: usize) -> i64;
        fn vf_identifier(id: u32, o: *mut u8, ol: usize) -> i64;
        fn vf_commit(
            s: *const u8, sl: usize, r: *const u8, rl: usize, n: *mut u8, nl: usize, c: *mut u8, cl: usize,
        ) -> i64;
        fn vf_binding_factors(
            s: *const u8, sl: usize, k: *const u8, kl: usize, m: *const u8, ml: usize, o: *mut u8, ol: usize,
        ) -> i64;
        fn vf_sign(
            n: *const u8, nl: usize, c: *const u8, cl: usize, id: u32, s: *const u8, sl: usize,
            vs: *const u8, vsl: usize, vk: *const u8, vkl: usize, min: u32, g: *const u8, gl: usize,
            m: *const u8, ml: usize, o: *mut u8, ol: usize,
        ) -> i64;
        fn vf_verify_share(
            id: u32, vs: *const u8, vsl: usize, z: *const u8, zl: usize, g: *const u8, gl: usize,
            k: *const u8, kl: usize, m: *const u8, ml: usize,
        ) -> i64;
        fn vf_aggregate(
            g: *const u8, gl: usize, m: *const u8, ml: usize, z: *const u8, zl: usize, k: *const u8, kl: usize,
            vs: *const u8, vsl: usize, min: u32, o: *mut u8, ol: usize,
        ) -> i64;
        fn vf_verify(k: *const u8, kl: usize, m: *const u8, ml: usize, s: *const u8, sl: usize) -> i64;
        fn vf_tweak(r: *const u8, rl: usize, k: *const u8, kl: usize, o: *mut u8, ol: usize) -> i64;
        fn vf_key_package(
            id: u32, s: *const u8, sl: usize, r: *const u8, rl: usize, v: *const u8, vl: usize,
            k: *const u8, kl: usize, o: *mut u8, ol: usize,
        ) -> i64;
        fn blood_last_trap_code() -> i32;
    }

    /// The code of the call that just returned on this thread, or TRAPPED.
    /// No function of the seam gives 0, which is what a trapped one gives.
    fn checked(r: i64) -> i64 {
        if unsafe { blood_last_trap_code() } != 0 || r == 0 { TRAPPED } else { r }
    }

    pub fn fe(op: u32, a: &[u8], b: &[u8], out: &mut [u8]) -> i64 {
        checked(unsafe { vf_fe(op, a.as_ptr(), a.len(), b.as_ptr(), b.len(), out.as_mut_ptr(), out.len()) })
    }

    pub fn sc(op: u32, a: &[u8], b: &[u8], out: &mut [u8]) -> i64 {
        checked(unsafe { vf_sc(op, a.as_ptr(), a.len(), b.as_ptr(), b.len(), out.as_mut_ptr(), out.len()) })
    }

    pub fn pt(op: u32, a: &[u8], b: &[u8], s: &[u8], out: &mut [u8]) -> i64 {
        checked(unsafe {
            vf_pt(op, a.as_ptr(), a.len(), b.as_ptr(), b.len(), s.as_ptr(), s.len(), out.as_mut_ptr(), out.len())
        })
    }

    pub fn ed_verify(key: &[u8], msg: &[u8], sig: &[u8]) -> i64 {
        checked(unsafe { vf_ed_verify(key.as_ptr(), key.len(), msg.as_ptr(), msg.len(), sig.as_ptr(), sig.len()) })
    }

    pub fn identifier(id: u32) -> Result<[u8; 32], i64> {
        let mut o = [0u8; 32];
        match checked(unsafe { vf_identifier(id, o.as_mut_ptr(), 32) }) {
            YES => Ok(o),
            e => Err(e),
        }
    }

    /// (nonces, commitment)
    pub fn commit(secret: &[u8; 32], random: &[u8; 64]) -> Result<([u8; 64], [u8; 64]), i64> {
        let mut n = [0u8; 64];
        let mut c = [0u8; 64];
        match checked(unsafe { vf_commit(secret.as_ptr(), 32, random.as_ptr(), 64, n.as_mut_ptr(), 64, c.as_mut_ptr(), 64) }) {
            YES => Ok((n, c)),
            e => Err(e),
        }
    }

    pub fn binding_factors(signers: &[Signer], key: &[u8; 32], msg: &[u8]) -> Result<Vec<[u8; 32]>, i64> {
        let g = pack_signers(signers);
        let mut o = vec![0u8; signers.len() * 32];
        match checked(unsafe {
            vf_binding_factors(g.as_ptr(), g.len(), key.as_ptr(), 32, msg.as_ptr(), msg.len(), o.as_mut_ptr(), o.len())
        }) {
            YES => Ok(o.chunks(32).map(|c| c.try_into().unwrap()).collect()),
            e => Err(e),
        }
    }

    pub fn sign(
        nonces: &[u8; 64], commitment: &[u8; 64], me: &Member, key: &[u8; 32], min: u16,
        signers: &[Signer], msg: &[u8],
    ) -> Result<[u8; 32], i64> {
        let g = pack_signers(signers);
        let mut o = [0u8; 32];
        match checked(unsafe {
            vf_sign(
                nonces.as_ptr(), 64, commitment.as_ptr(), 64, me.id as u32, me.secret.as_ptr(), 32,
                me.verifying_share.as_ptr(), 32, key.as_ptr(), 32, min as u32, g.as_ptr(), g.len(),
                msg.as_ptr(), msg.len(), o.as_mut_ptr(), 32,
            )
        }) {
            YES => Ok(o),
            e => Err(e),
        }
    }

    pub fn verify_share(
        id: u16, verifying_share: &[u8; 32], share: &[u8; 32], signers: &[Signer], key: &[u8; 32], msg: &[u8],
    ) -> Result<bool, i64> {
        let g = pack_signers(signers);
        match checked(unsafe {
            vf_verify_share(
                id as u32, verifying_share.as_ptr(), 32, share.as_ptr(), 32, g.as_ptr(), g.len(),
                key.as_ptr(), 32, msg.as_ptr(), msg.len(),
            )
        }) {
            YES => Ok(true),
            NO => Ok(false),
            e => Err(e),
        }
    }

    pub fn aggregate(
        signers: &[Signer], msg: &[u8], shares: &[Entry], key: &[u8; 32], verifying_shares: &[Entry], min: u16,
    ) -> Result<[u8; 64], i64> {
        let g = pack_signers(signers);
        let z = pack_entries(shares);
        let v = pack_entries(verifying_shares);
        let mut o = [0u8; 64];
        match checked(unsafe {
            vf_aggregate(
                g.as_ptr(), g.len(), msg.as_ptr(), msg.len(), z.as_ptr(), z.len(), key.as_ptr(), 32,
                v.as_ptr(), v.len(), min as u32, o.as_mut_ptr(), 64,
            )
        }) {
            YES => Ok(o),
            e => Err(e),
        }
    }

    pub fn verify(key: &[u8; 32], msg: &[u8], sig: &[u8; 64]) -> Result<bool, i64> {
        match checked(unsafe { vf_verify(key.as_ptr(), 32, msg.as_ptr(), msg.len(), sig.as_ptr(), 64) }) {
            YES => Ok(true),
            NO => Ok(false),
            e => Err(e),
        }
    }

    pub fn tweak(root: &[u8; 32], key_id: &[u8; 16]) -> Result<[u8; 32], i64> {
        let mut o = [0u8; 32];
        match checked(unsafe { vf_tweak(root.as_ptr(), 32, key_id.as_ptr(), 16, o.as_mut_ptr(), 32) }) {
            YES => Ok(o),
            e => Err(e),
        }
    }

    /// (secret share, verifying share, verifying key) of the moved key.
    pub fn key_package(
        id: u16, root_share: &[u8; 32], root: &[u8; 32], root_verifying_share: &[u8; 32], key_id: &[u8; 16],
    ) -> Result<([u8; 32], [u8; 32], [u8; 32]), i64> {
        let mut o = [0u8; 96];
        match checked(unsafe {
            vf_key_package(
                id as u32, root_share.as_ptr(), 32, root.as_ptr(), 32, root_verifying_share.as_ptr(), 32,
                key_id.as_ptr(), 16, o.as_mut_ptr(), 96,
            )
        }) {
            YES => Ok((o[..32].try_into().unwrap(), o[32..64].try_into().unwrap(), o[64..].try_into().unwrap())),
            e => Err(e),
        }
    }
}

pub mod rust {
    use super::*;
    use curve25519_dalek::edwards::{CompressedEdwardsY, EdwardsPoint};
    use curve25519_dalek::traits::{Identity, IsIdentity};
    use curve25519_dalek::Scalar;
    use frost_ed25519 as frost;
    use frost_ed25519::Group as _;
    use num_bigint::BigUint;
    use std::collections::BTreeMap;

    // ------------------------------------------------------------ field
    //
    // curve25519-dalek keeps its field private, so the reference for the
    // field alone is big-integer arithmetic mod p; dalek itself is the
    // reference from points up (decompression runs its sqrt_ratio_i).

    pub fn p() -> BigUint {
        (BigUint::from(1u8) << 255) - BigUint::from(19u8)
    }

    /// As dalek's FieldElement::from_bytes: bit 255 dropped, then mod p.
    pub fn fe_decode(b: &[u8]) -> BigUint {
        let mut c = [0u8; 32];
        c.copy_from_slice(b);
        c[31] &= 127;
        BigUint::from_bytes_le(&c) % p()
    }

    pub fn fe_encode(x: &BigUint) -> [u8; 32] {
        let mut o = [0u8; 32];
        let b = x.to_bytes_le();
        o[..b.len()].copy_from_slice(&b);
        o
    }

    /// The answer of blood::fe for `op`: (code, out).
    pub fn fe(op: u32, a: &[u8], b: &[u8]) -> (i64, [u8; 32]) {
        let p = p();
        let x = fe_decode(a);
        let y = fe_decode(b);
        let two = BigUint::from(2u8);
        let yes = |c: bool| if c { YES } else { NO };
        let r = match op {
            0 => (&x + &y) % &p,
            1 => (&x + &p - &y) % &p,
            2 => (&x * &y) % &p,
            3 => (&x * &x) % &p,
            4 => x.modpow(&(&p - &two), &p),
            5 => (&p - &x) % &p,
            6 => x,
            7 => {
                let (ok, r) = sqrt_ratio_i(&x, &y);
                return (yes(ok), fe_encode(&r));
            }
            8 => return (yes(x == y), [0; 32]),
            9 => return (yes(x.bit(0)), [0; 32]),
            10 => {
                let k = (b[0] & 63) as u32 + 1;
                x.modpow(&(BigUint::from(1u8) << k), &p)
            }
            11 => ((&x + &y) * (&x + &x)) % &p,
            _ => unreachable!(),
        };
        (YES, fe_encode(&r))
    }

    /// What curve25519-dalek documents for `sqrt_ratio_i`.
    fn sqrt_ratio_i(u: &BigUint, v: &BigUint) -> (bool, BigUint) {
        let p = p();
        let zero = BigUint::from(0u8);
        let i = BigUint::from(2u8).modpow(&((&p - BigUint::from(1u8)) / BigUint::from(4u8)), &p);
        let even = |r: BigUint| if r.bit(0) { &p - r } else { r };
        // A square root of x, if it has one.
        let root = |x: &BigUint| -> Option<BigUint> {
            let r = x.modpow(&((&p + BigUint::from(3u8)) / BigUint::from(8u8)), &p);
            if (&r * &r) % &p == *x {
                Some(r)
            } else {
                let r = (&r * &i) % &p;
                if (&r * &r) % &p == *x { Some(r) } else { None }
            }
        };
        if *u == zero {
            return (true, zero);
        }
        if *v == zero {
            return (false, zero);
        }
        let q = (u * v.modpow(&(&p - BigUint::from(2u8)), &p)) % &p;
        match root(&q) {
            Some(r) => (true, even(r)),
            None => (false, even(root(&((&q * &i) % &p)).expect("i*u/v is a square when u/v is not"))),
        }
    }

    // ---------------------------------------------------------- scalars

    pub fn sc(op: u32, a: &[u8], b: &[u8]) -> (i64, [u8; 32]) {
        if op == 6 {
            let w: [u8; 64] = a.try_into().unwrap();
            return (YES, Scalar::from_bytes_mod_order_wide(&w).to_bytes());
        }
        let a32: [u8; 32] = a.try_into().unwrap();
        if op == 7 {
            return match Option::<Scalar>::from(Scalar::from_canonical_bytes(a32)) {
                Some(s) => (YES, s.to_bytes()),
                None => (NO, [0; 32]),
            };
        }
        let x = Scalar::from_bytes_mod_order(a32);
        let y = Scalar::from_bytes_mod_order(b.try_into().unwrap());
        let r = match op {
            0 => x + y,
            1 => x - y,
            2 => x * y,
            3 => x.invert(),
            4 => -x,
            5 => x,
            _ => unreachable!(),
        };
        (YES, r.to_bytes())
    }

    // ----------------------------------------------------------- points

    pub fn pt(op: u32, a: &[u8; 32], b: &[u8; 32], s: &[u8; 32]) -> (i64, [u8; 32]) {
        let k = Scalar::from_bytes_mod_order(*s);
        if op == 5 {
            return (YES, EdwardsPoint::mul_base(&k).compress().to_bytes());
        }
        let Some(p) = CompressedEdwardsY(*a).decompress() else { return (NO, [0; 32]) };
        let out = |q: EdwardsPoint| (YES, q.compress().to_bytes());
        match op {
            0 => {
                let mut r = 16;
                if p.is_identity() {
                    r += 1;
                }
                if p.is_small_order() {
                    r += 2;
                }
                if p.is_torsion_free() {
                    r += 4;
                }
                if frost::Ed25519Group::deserialize(a).is_ok() {
                    r += 8;
                }
                (r, p.compress().to_bytes())
            }
            2 => out(p + p),
            3 => out(-p),
            4 | 7 => out(p * k),
            6 => {
                let t = Scalar::from_bytes_mod_order(*b);
                out(EdwardsPoint::vartime_double_scalar_mul_basepoint(&k, &p, &t))
            }
            _ => {
                let Some(q) = CompressedEdwardsY(*b).decompress() else { return (NO, [0; 32]) };
                match op {
                    1 => out(p + q),
                    8 => out(p - q),
                    9 => (if p == q { YES } else { NO }, [0; 32]),
                    _ => unreachable!(),
                }
            }
        }
    }

    pub fn identity_bytes() -> [u8; 32] {
        EdwardsPoint::identity().compress().to_bytes()
    }

    // ---------------------------------------------------------- Ed25519

    /// ed25519-dalek's default `verify`.
    pub fn ed_verify(key: &[u8; 32], msg: &[u8], sig: &[u8]) -> bool {
        use ed25519_dalek::Verifier;
        let Ok(k) = ed25519_dalek::VerifyingKey::from_bytes(key) else { return false };
        let Ok(s) = ed25519_dalek::Signature::from_slice(sig) else { return false };
        k.verify(msg, &s).is_ok()
    }

    pub fn ed_sign(seed: &[u8; 32], msg: &[u8]) -> ([u8; 32], [u8; 64]) {
        use ed25519_dalek::Signer;
        let k = ed25519_dalek::SigningKey::from_bytes(seed);
        (k.verifying_key().to_bytes(), k.sign(msg).to_bytes())
    }

    // ------------------------------------------------------------ FROST

    fn ident(id: u16) -> Result<frost::Identifier, i64> {
        frost::Identifier::try_from(id).map_err(|_| BAD_IDENTIFIER)
    }

    pub fn identifier(id: u16) -> Result<[u8; 32], i64> {
        Ok(ident(id)?.serialize().try_into().unwrap())
    }

    /// The codes blood/frost's seam gives for the same refusals.
    fn code(e: frost::Error, ids: &BTreeMap<frost::Identifier, u16>) -> i64 {
        use frost_core::Error as E;
        match e {
            E::InvalidSignatureShare { culprits } => invalid_share(ids[&culprits[0]]),
            E::IncorrectNumberOfCommitments => TOO_FEW_COMMITMENTS,
            E::MissingCommitment => MISSING_COMMITMENT,
            E::IncorrectCommitment => INCORRECT_COMMITMENT,
            E::UnknownIdentifier => UNKNOWN_IDENTIFIER,
            E::IncorrectNumberOfShares => TOO_FEW_SHARES,
            E::IdentityCommitment => IDENTITY_COMMITMENT,
            E::InvalidSignature => INVALID_SIGNATURE,
            _ => OTHER,
        }
    }

    /// A dealer's key for `ids` with threshold `min`: the group key and
    /// each member's part.
    pub fn deal(ids: &[u16], min: u16, rng: &mut Rng) -> ([u8; 32], Vec<Member>) {
        let list: Vec<frost::Identifier> = ids.iter().map(|i| ident(*i).unwrap()).collect();
        let (shares, public) = frost::keys::generate_with_dealer(
            ids.len() as u16,
            min,
            frost::keys::IdentifierList::Custom(&list),
            rng,
        )
        .expect("a dealing");
        let key: [u8; 32] = public.verifying_key().serialize().unwrap().try_into().unwrap();
        let members = ids
            .iter()
            .map(|id| {
                let pkg = frost::keys::KeyPackage::try_from(shares[&ident(*id).unwrap()].clone()).expect("a share");
                Member {
                    id: *id,
                    secret: pkg.signing_share().serialize().try_into().unwrap(),
                    verifying_share: pkg.verifying_share().serialize().unwrap().try_into().unwrap(),
                }
            })
            .collect();
        (key, members)
    }

    /// The generator frost-ed25519 draws a commit's 64 bytes from.
    struct Replay<'a>(&'a [u8]);

    impl frost::rand_core::RngCore for Replay<'_> {
        fn next_u32(&mut self) -> u32 {
            unreachable!()
        }
        fn next_u64(&mut self) -> u64 {
            unreachable!()
        }
        fn fill_bytes(&mut self, dst: &mut [u8]) {
            let (a, b) = self.0.split_at(dst.len());
            dst.copy_from_slice(a);
            self.0 = b;
        }
        fn try_fill_bytes(&mut self, dst: &mut [u8]) -> Result<(), frost::rand_core::Error> {
            self.fill_bytes(dst);
            Ok(())
        }
    }

    impl frost::rand_core::CryptoRng for Replay<'_> {}

    /// frost-ed25519's `round1::commit` with these 64 bytes as its
    /// randomness: (hiding ‖ binding nonces, hiding ‖ binding commitments).
    pub fn commit(secret: &[u8; 32], random: &[u8; 64]) -> Result<([u8; 64], [u8; 64]), i64> {
        let share = frost::keys::SigningShare::deserialize(secret).map_err(|_| BAD_SCALAR)?;
        let mut rng = Replay(random);
        let (nonces, commitments) = frost::round1::commit(&share, &mut rng);
        assert!(rng.0.is_empty(), "frost-ed25519 drew other than 64 bytes");
        let mut n = [0u8; 64];
        n[..32].copy_from_slice(&nonces.hiding().serialize());
        n[32..].copy_from_slice(&nonces.binding().serialize());
        let mut c = [0u8; 64];
        c[..32].copy_from_slice(&commitments.hiding().serialize().unwrap());
        c[32..].copy_from_slice(&commitments.binding().serialize().unwrap());
        Ok((n, c))
    }

    fn commitment(c: &[u8; 64]) -> Result<frost::round1::SigningCommitments, i64> {
        let point = |b: &[u8]| frost::round1::NonceCommitment::deserialize(b).map_err(|_| BAD_POINT);
        Ok(frost::round1::SigningCommitments::new(point(&c[..32])?, point(&c[32..])?))
    }

    struct Package {
        package: frost::SigningPackage,
        ids: BTreeMap<frost::Identifier, u16>,
    }

    fn package(signers: &[Signer], msg: &[u8]) -> Result<Package, i64> {
        let mut map = BTreeMap::new();
        let mut ids = BTreeMap::new();
        for (id, c) in signers {
            let i = ident(*id)?;
            ids.insert(i, *id);
            if map.insert(i, commitment(c)?).is_some() {
                return Err(DUPLICATE);
            }
        }
        Ok(Package { package: frost::SigningPackage::new(map, msg), ids })
    }

    fn verifying_key(key: &[u8; 32]) -> Result<frost::VerifyingKey, i64> {
        frost::VerifyingKey::deserialize(key).map_err(|_| BAD_POINT)
    }

    pub fn binding_factors(signers: &[Signer], key: &[u8; 32], msg: &[u8]) -> Result<Vec<[u8; 32]>, i64> {
        let p = package(signers, msg)?;
        let list = frost_core::compute_binding_factor_list(&p.package, &verifying_key(key)?, &[])
            .map_err(|e| code(e, &p.ids))?;
        Ok(p.ids.keys().map(|i| list.get(i).unwrap().serialize().try_into().unwrap()).collect())
    }

    pub fn sign(
        nonces: &[u8; 64], commitment_own: &[u8; 64], me: &Member, key: &[u8; 32], min: u16,
        signers: &[Signer], msg: &[u8],
    ) -> Result<[u8; 32], i64> {
        if signers.len() < min as usize {
            return Err(TOO_FEW_COMMITMENTS);
        }
        let p = package(signers, msg)?;
        let vk = verifying_key(key)?;
        let n = frost::round1::SigningNonces::from_nonces(
            frost_core::round1::Nonce::<frost::Ed25519Sha512>::deserialize(&nonces[..32]).map_err(|_| BAD_SCALAR)?,
            frost_core::round1::Nonce::<frost::Ed25519Sha512>::deserialize(&nonces[32..]).map_err(|_| BAD_SCALAR)?,
        );
        // The nonces are the ones behind `commitment_own`.
        let own = commitment(commitment_own)?;
        assert!(n.commitments() == &own);
        let pkg = frost::keys::KeyPackage::new(
            ident(me.id)?,
            frost::keys::SigningShare::deserialize(&me.secret).map_err(|_| BAD_SCALAR)?,
            frost::keys::VerifyingShare::deserialize(&me.verifying_share).map_err(|_| BAD_POINT)?,
            vk,
            min,
        );
        let z = frost::round2::sign(&p.package, &n, &pkg).map_err(|e| code(e, &p.ids))?;
        Ok(z.serialize().try_into().unwrap())
    }

    pub fn verify_share(
        id: u16, verifying_share: &[u8; 32], share: &[u8; 32], signers: &[Signer], key: &[u8; 32], msg: &[u8],
    ) -> Result<bool, i64> {
        let vs = frost::keys::VerifyingShare::deserialize(verifying_share).map_err(|_| BAD_POINT)?;
        let z = frost::round2::SignatureShare::deserialize(share).map_err(|_| BAD_SCALAR)?;
        let p = package(signers, msg)?;
        match frost_core::verify_signature_share(ident(id)?, &vs, &z, &p.package, &verifying_key(key)?) {
            Ok(()) => Ok(true),
            Err(frost_core::Error::InvalidSignatureShare { .. }) => Ok(false),
            Err(e) => Err(code(e, &p.ids)),
        }
    }

    pub fn aggregate(
        signers: &[Signer], msg: &[u8], shares: &[Entry], key: &[u8; 32], verifying_shares: &[Entry], min: u16,
    ) -> Result<[u8; 64], i64> {
        // The counts first, as frost's aggregate has them before anything
        // is computed (the core's maps cannot be built with a bad entry,
        // which is the refusal below).
        if signers.len() != shares.len() {
            return Err(UNKNOWN_IDENTIFIER);
        }
        if shares.len() < min as usize {
            return Err(TOO_FEW_SHARES);
        }
        for (id, _) in signers {
            if !shares.iter().any(|(i, _)| i == id) || !verifying_shares.iter().any(|(i, _)| i == id) {
                return Err(UNKNOWN_IDENTIFIER);
            }
        }
        let p = package(signers, msg)?;
        let vk = verifying_key(key)?;
        let mut zs = BTreeMap::new();
        for (id, z) in shares {
            zs.insert(ident(*id)?, frost::round2::SignatureShare::deserialize(z).map_err(|_| BAD_SCALAR)?);
        }
        let mut vs = BTreeMap::new();
        for (id, v) in verifying_shares {
            vs.insert(ident(*id)?, frost::keys::VerifyingShare::deserialize(v).map_err(|_| BAD_POINT)?);
        }
        let public = frost::keys::PublicKeyPackage::new(vs, vk, Some(min));
        let sig = frost::aggregate(&p.package, &zs, &public).map_err(|e| code(e, &p.ids))?;
        Ok(sig.serialize().unwrap().try_into().unwrap())
    }

    /// frost-ed25519's verification of a serialized signature.
    pub fn verify(key: &[u8; 32], msg: &[u8], sig: &[u8; 64]) -> Result<bool, i64> {
        let vk = verifying_key(key)?;
        // A signature's R is a group element and its z a scalar, or it is
        // not a signature: which of the two fails is found by reading each.
        if frost::Ed25519Group::deserialize(sig[..32].try_into().unwrap()).is_err() {
            return Err(BAD_POINT);
        }
        let s = frost::Signature::deserialize(sig).map_err(|_| BAD_SCALAR)?;
        Ok(vk.verify(msg, &s).is_ok())
    }

    // -------------------------------------- the core's moved keys
    //
    // Transcribed from crates/vulti-core/src/frost.rs and group.rs (their
    // functions are private): the same crates, the same calls.

    pub fn tweak(root: &[u8; 32], key_id: &[u8; 16]) -> [u8; 32] {
        use sha2::Digest;
        let dst = b"vulti/ssh-key/v1";
        let mut h = sha2::Sha512::new();
        h.update((dst.len() as u32).to_be_bytes());
        h.update(dst);
        for p in [&root[..], &key_id[..]] {
            h.update((p.len() as u32).to_be_bytes());
            h.update(p);
        }
        let d: [u8; 64] = h.finalize().into();
        Scalar::from_bytes_mod_order_wide(&d).to_bytes()
    }

    fn ed_public(bytes: &[u8; 32]) -> Result<EdwardsPoint, i64> {
        let p = CompressedEdwardsY(*bytes).decompress().ok_or(BAD_POINT)?;
        if p.compress().to_bytes() != *bytes || p.is_identity() || !p.is_torsion_free() {
            return Err(BAD_POINT);
        }
        Ok(p)
    }

    fn moved(p: &[u8; 32], t: &Scalar) -> Result<[u8; 32], i64> {
        let q = ed_public(p)? + EdwardsPoint::mul_base(t);
        if q.is_identity() || !q.is_torsion_free() {
            return Err(BAD_POINT);
        }
        Ok(q.compress().to_bytes())
    }

    pub fn key_package(
        id: u16, root_share: &[u8; 32], root: &[u8; 32], root_verifying_share: &[u8; 32], key_id: &[u8; 16],
    ) -> Result<([u8; 32], [u8; 32], [u8; 32]), i64> {
        ident(id)?;
        let t = Scalar::from_canonical_bytes(tweak(root, key_id)).unwrap();
        let s = Option::<Scalar>::from(Scalar::from_canonical_bytes(*root_share)).ok_or(BAD_SCALAR)?;
        let vs = moved(root_verifying_share, &t)?;
        let vk = moved(root, &t)?;
        Ok(((s + t).to_bytes(), vs, vk))
    }
}

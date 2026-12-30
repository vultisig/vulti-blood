//! blood/sshroot's root.blood against vulti-core's frost.rs, on the same
//! random bytes. As tests/ssh.rs: VR_SEED, VR_FIRST and VR_CASES replay a
//! case, VR_PERCENT scales the counts.
use curve25519_dalek::Scalar;
use rand_core::{TryCryptoRng, TryRng};
use std::collections::BTreeMap;
use std::convert::Infallible;
use vr_sshroot::cases::*;
use vr_sshroot::run::*;
use vr_sshroot::*;
use vulti_core::frost::RootShare;
use vulti_core::sharing::{dkg_deal_on, dkg_finalize_from, reshare_deal, reshare_finalize};
use vulti_core::Ed25519;

/// One side's functions, so that every signer can be either side.
#[derive(Clone, Copy, PartialEq)]
enum Side {
    Blood,
    Rust,
}

impl Side {
    fn commit(self, s: &Share, k: &[u8], r: &[u8; 64]) -> Out {
        if self == Side::Blood { blood::commit(s, k, r) } else { rust::commit(s, k, r) }
    }
    fn sign(self, s: &Share, k: &[u8], r: &[u8; 64], data: &[u8], key: &[u8], c: &[Part]) -> Out {
        if self == Side::Blood { blood::sign_share(s, k, k, r, data, key, c) } else { rust::sign_share(s, k, k, r, data, key, c) }
    }
    fn cosign(self, s: &Share, k: &[u8], data: &[u8], key: &[u8], asker: u8, c: &[u8], r: &[u8; 64]) -> Out {
        if self == Side::Blood { blood::cosign(s, k, data, key, asker, c, r) } else { rust::cosign(s, k, data, key, asker, c, r) }
    }
    fn aggregate(self, p: &Pub, k: &[u8], data: &[u8], key: &[u8], c: &[Part], z: &[Part]) -> Out {
        if self == Side::Blood { blood::aggregate(p, k, data, key, c, z) } else { rust::aggregate(p, k, data, key, c, z) }
    }
}

/// One signature as two devices make one, each step by the side named.
#[allow(clippy::too_many_arguments)]
fn whole(
    asker: (Side, &Share), other: (Side, &Share), last: Side, k: &[u8], data: &[u8], key: &[u8], r1: &[u8; 64], r2: &[u8; 64],
) -> Result<(Vec<u8>, Vec<u8>, Vec<u8>, Vec<u8>, Vec<u8>), i64> {
    let mine = asker.0.commit(asker.1, k, r1)?;
    let theirs = other.0.cosign(other.1, k, data, key, asker.1.id, &mine, r2)?;
    let (tc, tz) = (theirs[..64].to_vec(), theirs[64..].to_vec());
    let c = [(asker.1.id, mine.clone()), (other.1.id, tc.clone())];
    let own = asker.0.sign(asker.1, k, r1, data, key, &c)?;
    let z = [(asker.1.id, own.clone()), (other.1.id, tz.clone())];
    let sig = last.aggregate(&asker.1.public, k, data, key, &c, &z)?;
    Ok((mine, tc, own, tz, sig))
}

/// Whole signatures by two devices: every byte that crosses is the same,
/// Blood and Rust devices sign together in both roles, and ed25519-dalek
/// verifies.
#[test]
fn signings() {
    let mut run = Run::new("signings", 11, 25_000);
    run.each(|run, i| {
        let mut rng = run.rng(i);
        let n = 2 + rng.upto(4) as usize;
        let members = ids(&mut rng, n);
        let root = deal(&mut rng, 2, &members);
        let key_id = rng.bytes(16);
        let (b, r) = (blood::public_key(&root.public, &key_id), rust::public_key(&root.public, &key_id));
        run.same(i, "public_key", &b, &r);
        let Ok(public) = r else { return };
        let blob = rust::ed25519_blob(&public.clone().try_into().unwrap()).unwrap();
        let data = signable_data(&mut rng, "ssh-ed25519", &blob);
        let (asker, other) = (root.share(members[0]), root.share(members[1]));
        let (r1, r2): ([u8; 64], [u8; 64]) = (rng.array(), rng.array());
        use Side::*;
        let b = whole((Blood, &asker), (Blood, &other), Blood, &key_id, &data, &blob, &r1, &r2);
        let r = whole((Rust, &asker), (Rust, &other), Rust, &key_id, &data, &blob, &r1, &r2);
        match (&b, &r) {
            (Ok(b), Ok(r)) => {
                for (what, b, r) in [
                    ("commit", &b.0, &r.0), ("cosign's commitment", &b.1, &r.1), ("sign_share", &b.2, &r.2),
                    ("cosign's share", &b.3, &r.3), ("aggregate", &b.4, &r.4),
                ] {
                    run.same(i, what, &Ok(b.clone()), &Ok(r.clone()));
                }
                run.must(i, "ed25519-dalek verifies", rust::verifies(&public, &data, &b.4));
                run.count(if data.starts_with(b"SSHSIG") { "signature" } else { "sign_in" });
            }
            _ => run.fail(i, "whole", format!("blood {:?} / rust {:?}", b.as_ref().err(), r.as_ref().err())),
        }
        // Devices of two kinds, with fresh random bytes.
        let (r1, r2): ([u8; 64], [u8; 64]) = (rng.array(), rng.array());
        for (a, o, last) in [(Blood, Rust, Rust), (Rust, Blood, Blood)] {
            let s = whole((a, &asker), (o, &other), last, &key_id, &data, &blob, &r1, &r2);
            run.must(i, "a mixed pair's signature verifies", s.is_ok_and(|s| rust::verifies(&public, &data, &s.4)));
        }
    });
    run.done();
}

/// The four operations on one scene, both sides, and the same answers.
struct Scene {
    a: Share,
    b: Share,
    /// What the aggregator holds of the root.
    public: Pub,
    key_id: Vec<u8>,
    nonce_key_id: Vec<u8>,
    data: Vec<u8>,
    key: Vec<u8>,
    asker: u8,
    asker_c: Vec<u8>,
    r1: [u8; 64],
    r2: [u8; 64],
    commitments: Vec<Part>,
    shares: Vec<Part>,
}

/// Something wrong (or odd) in one place or several: both sides say the
/// same of all four operations.
#[test]
fn refusals() {
    let mut run = Run::new("refusals", 12, 40_000);
    run.each(|run, i| {
        let mut rng = run.rng(i);
        // Mostly the core's threshold of two; the others both sides take too.
        let t = if rng.one_in(8) { *rng.pick(&[0u8, 1, 3, 4]) } else { 2 };
        let n = (t.max(2) as u64 + rng.upto(2)) as usize;
        let members = ids(&mut rng, n);
        let root = deal(&mut rng, t, &members);
        let key_id = rng.bytes(16);
        let public = rust::public_key(&root.public, &key_id).unwrap();
        let blob = rust::ed25519_blob(&public.clone().try_into().unwrap()).unwrap();
        let data = signable_data(&mut rng, "ssh-ed25519", &blob);
        // Honest rounds first, by Rust, for `t` signers.
        let signers = &members[..(t as usize).clamp(1, n)];
        let rs: Vec<[u8; 64]> = signers.iter().map(|_| rng.array()).collect();
        let commitments: Vec<Part> =
            signers.iter().zip(&rs).map(|(&m, r)| (m, rust::commit(&root.share(m), &key_id, r).unwrap())).collect();
        let shares: Vec<Part> = signers
            .iter()
            .zip(&rs)
            .map(|(&m, r)| {
                let z = rust::sign_share(&root.share(m), &key_id, &key_id, r, &data, &blob, &commitments);
                (m, z.unwrap_or_else(|_| rng.bytes(32)))
            })
            .collect();
        let mut s = Scene {
            a: root.share(signers[0]),
            b: root.share(members[1]),
            public: root.public.clone(),
            nonce_key_id: key_id.clone(),
            key_id,
            data,
            key: blob,
            asker: signers[0],
            asker_c: commitments[0].1.clone(),
            r1: rs[0],
            r2: *rs.get(1).unwrap_or(&rs[0]),
            commitments,
            shares,
        };
        let kind = rng.upto(26);
        spoil(&mut rng, &mut s, kind, &root);
        if rng.one_in(6) {
            let more = rng.upto(26);
            spoil(&mut rng, &mut s, more, &root);
        }
        let k = &s.key_id;
        let ops: [(&str, Out, Out); 5] = [
            ("public_key", blood::public_key(&s.public, k), rust::public_key(&s.public, k)),
            ("commit", blood::commit(&s.a, k, &s.r1), rust::commit(&s.a, k, &s.r1)),
            (
                "sign_share",
                blood::sign_share(&s.a, k, &s.nonce_key_id, &s.r1, &s.data, &s.key, &s.commitments),
                rust::sign_share(&s.a, k, &s.nonce_key_id, &s.r1, &s.data, &s.key, &s.commitments),
            ),
            (
                "cosign",
                blood::cosign(&s.b, k, &s.data, &s.key, s.asker, &s.asker_c, &s.r2),
                rust::cosign(&s.b, k, &s.data, &s.key, s.asker, &s.asker_c, &s.r2),
            ),
            (
                "aggregate",
                blood::aggregate(&s.public, k, &s.data, &s.key, &s.commitments, &s.shares),
                rust::aggregate(&s.public, k, &s.data, &s.key, &s.commitments, &s.shares),
            ),
        ];
        let mut all = format!("{kind:02}");
        for (what, b, r) in &ops {
            run.same(i, &format!("kind {kind}, t {t}: {what}"), b, r);
            all = format!("{all}:{}", label(r));
            if r.is_err() {
                run.count(format!("refused_{what}"));
            }
        }
        if ops.iter().any(|(_, _, r)| r.is_err()) {
            run.count("scenes_with_a_refusal");
        }
        if std::env::var("VR_DETAIL").is_ok() {
            run.count(all);
        }
    });
    run.done();
}

fn spoil(rng: &mut Rng, s: &mut Scene, kind: u64, root: &Root) {
    let flip = |rng: &mut Rng, b: &mut [u8]| {
        if !b.is_empty() {
            let at = rng.upto(b.len() as u64 - 1) as usize;
            b[at] ^= 1 << rng.upto(7);
        }
    };
    let which = |rng: &mut Rng, n: usize| rng.upto(n.max(1) as u64 - 1) as usize;
    match kind {
        // Nothing: both sides give bytes.
        0 => {}
        // A signature share: a bit, another scalar, no scalar, another length.
        1..=3 if !s.shares.is_empty() => {
            let at = which(rng, s.shares.len());
            match kind {
                1 => flip(rng, &mut s.shares[at].1),
                2 => s.shares[at].1 = scalar(rng).to_bytes().to_vec(),
                _ => s.shares[at].1 = if rng.one_in(2) { odd_scalar(rng).to_vec() } else { rng.some(70) },
            }
        }
        // A commitment: a bit, an odd point, another good one, another length.
        4..=7 if !s.commitments.is_empty() => {
            let at = which(rng, s.commitments.len());
            let mut c = s.commitments[at].1.clone();
            if kind == 5 || kind == 6 {
                c.resize(64, 0); // an earlier spoil may have cut it
            }
            match kind {
                4 => flip(rng, &mut c),
                5 => {
                    let half = 32 * rng.upto(1) as usize;
                    c[half..half + 32].copy_from_slice(&odd_point(rng));
                }
                6 => c[..32].copy_from_slice(&point(&scalar(rng))),
                _ => c = if rng.one_in(2) { c[..c.len().min(rng.upto(63) as usize)].to_vec() } else { [c, rng.bytes(1)].concat() },
            }
            s.asker_c = c.clone();
            s.commitments[at].1 = c;
        }
        // The devices named: itself, zero, a stranger.
        8 => s.asker = s.b.id,
        9 => s.asker = 0,
        10 => s.asker = 255,
        11 if !s.commitments.is_empty() => {
            let at = which(rng, s.commitments.len());
            s.commitments[at].0 = *rng.pick(&[0u8, 255, 1]);
        }
        12 if !s.shares.is_empty() => {
            let at = which(rng, s.shares.len());
            s.shares[at].0 = *rng.pick(&[0u8, 255, 1]);
        }
        // Too few, too many.
        13 => {
            s.commitments.pop();
        }
        14 => {
            let c = [point(&scalar(rng)), point(&scalar(rng))].concat();
            s.commitments.push((254, c));
        }
        15 => {
            if rng.one_in(2) {
                s.shares.pop();
            } else {
                s.shares.push((254, scalar(rng).to_bytes().to_vec()));
            }
        }
        // Nonces of another key; a key id of another length, or another.
        16 => s.nonce_key_id = rng.bytes(16),
        17 => {
            let n = *rng.pick(&[0usize, 15, 16, 17, 32]);
            s.key_id = rng.bytes(n);
            if rng.one_in(2) {
                s.nonce_key_id = s.key_id.clone();
            }
        }
        // Other bytes to sign: for another key, not signable, another kind.
        18 => {
            let other = rust::ed25519_blob(&point(&scalar(rng))).unwrap();
            s.data = signable_data(rng, "ssh-ed25519", &other);
            if rng.one_in(2) {
                s.key = other;
            }
        }
        19 => {
            if rng.one_in(2) {
                damage(rng, &mut s.data);
            } else {
                damage(rng, &mut s.key);
            }
        }
        // The share: another scalar, no scalar, the one the tweak cancels.
        20 => s.a.secret = scalar(rng).to_bytes(),
        21 => {
            s.a.secret = odd_scalar(rng);
            s.b.secret = odd_scalar(rng);
        }
        22 => s.a.secret = (-tweak(&s.a.public.group, &s.key_id)).to_bytes(),
        // The public description: a member gone, zero or cancelled by the
        // tweak; an odd point; another threshold; another root's.
        23 => {
            let cancelled = point(&-tweak(&s.public.group, &s.key_id));
            let what = rng.upto(3);
            let (a, b) = (s.a.id, s.b.id);
            for p in [&mut s.public, &mut s.a.public, &mut s.b.public] {
                match what {
                    0 => p.members.retain(|(id, _)| *id != a),
                    1 => p.members.retain(|(id, _)| *id != b),
                    2 => p.members.push((0, point(&Scalar::ONE))),
                    _ => p.members.iter_mut().filter(|(id, _)| *id == a).for_each(|(_, v)| *v = cancelled),
                }
            }
        }
        24 => {
            let odd = odd_point(rng);
            let what = rng.upto(2);
            for p in [&mut s.public, &mut s.a.public, &mut s.b.public] {
                match what {
                    0 => p.group = odd,
                    1 => p.members[0].1 = odd,
                    _ => p.cosigners.push((201, odd)),
                }
            }
        }
        25 => {
            let t = rng.upto(4) as u8;
            for p in [&mut s.public, &mut s.a.public, &mut s.b.public] {
                p.threshold = t;
            }
        }
        // A share of the epoch before: another line through the same root.
        _ => {
            let mut coeffs = root.coeffs.clone();
            for c in coeffs.iter_mut().skip(1) {
                *c = scalar(rng);
            }
            let id = Scalar::from(s.a.id);
            s.a.secret = coeffs.iter().rev().fold(Scalar::ZERO, |acc, c| acc * id + c).to_bytes();
            if rng.one_in(2) {
                s.a.id = 0;
            }
        }
    }
}

/// The public functions alone, on roots good and odd.
#[test]
fn public_keys_and_contexts() {
    let mut run = Run::new("public_keys_and_contexts", 13, 40_000);
    run.each(|run, i| {
        let mut rng = run.rng(i);
        let mut root = deal(&mut rng, 2, &[1, 2, 3]);
        match rng.upto(9) {
            0 => root.public.group = odd_point(&mut rng),
            1 => root.public.members[1].1 = odd_point(&mut rng),
            2 => root.public.cosigners.push((9, odd_point(&mut rng))),
            _ => {}
        }
        let n = if rng.one_in(5) { rng.upto(33) as usize } else { 16 };
        let key_id = rng.bytes(n);
        let (b, r) = (blood::public_key(&root.public, &key_id), rust::public_key(&root.public, &key_id));
        run.count(format!("key_{}", label(&b)));
        run.same(i, "public_key", &b, &r);
        let (v, e, p) = (rng.some(100), rng.u64() as u32, rng.some(10));
        run.same(i, "root_context", &blood::root_context(&v, e, &p), &rust::root_context(&v, e, &p));
    });
    run.done();
}

struct CoreRng(Rng);
impl TryRng for CoreRng {
    type Error = Infallible;
    fn try_next_u32(&mut self) -> Result<u32, Infallible> {
        Ok(self.0.u64() as u32)
    }
    fn try_next_u64(&mut self) -> Result<u64, Infallible> {
        Ok(self.0.u64())
    }
    fn try_fill_bytes(&mut self, dst: &mut [u8]) -> Result<(), Infallible> {
        dst.copy_from_slice(&self.0.bytes(dst.len()));
        Ok(())
    }
}
impl TryCryptoRng for CoreRng {}

/// Roots the CORE makes (its dealings) and reshares (its reshare), as
/// tests/frost.rs does, with the emergency key's id 4: Blood signs with
/// them, a reshare keeps the key, and an old share makes nothing.
#[test]
fn roots_of_the_core_and_reshares() {
    let mut run = Run::new("roots_of_the_core_and_reshares", 14, 1_000);
    run.each(|run, i| {
        let mut rng = CoreRng(run.rng(i));
        let dealers = [1u8, 2, 3];
        let members = [1u8, 2, 3, 4];
        let dealt: Vec<_> = dealers.iter().map(|&d| dkg_deal_on::<Ed25519>(d, 2, b"ctx", &mut rng).unwrap()).collect();
        let dealings: Vec<_> = dealt.iter().map(|(_, d)| d.clone()).collect();
        let old: Vec<RootShare> = members
            .iter()
            .map(|&me| {
                let got: BTreeMap<u8, Scalar> = dealt.iter().zip(dealers).map(|((s, _), d)| (d, s.share_for(me).unwrap())).collect();
                dkg_finalize_from(me, 2, &dealers, &members, b"ctx", &dealings, &got).unwrap()
            })
            .collect();
        let who = [1u8, 2];
        let dealt: Vec<_> = old[..2].iter().map(|s| reshare_deal(s, &who, 2, &mut rng).unwrap()).collect();
        let dealings: Vec<_> = dealt.iter().map(|(_, d)| d.clone()).collect();
        let new: Vec<RootShare> = members
            .iter()
            .map(|&me| {
                let got: BTreeMap<u8, Scalar> = dealt.iter().zip(who).map(|((s, _), d)| (d, s.share_for(me).unwrap())).collect();
                reshare_finalize(me, &old[0].public, &who, 2, &members, &dealings, &got).unwrap()
            })
            .collect();
        let (old, new): (Vec<Share>, Vec<Share>) = (old.iter().map(rust::fields).collect(), new.iter().map(rust::fields).collect());
        let rng = &mut rng.0;
        let key_id = rng.bytes(16);
        let public = blood::public_key(&old[0].public, &key_id).unwrap();
        run.same(i, "the key after a reshare", &blood::public_key(&new[3].public, &key_id), &Ok(public.clone()));
        run.same(i, "the key, as Rust has it", &rust::public_key(&new[3].public, &key_id), &Ok(public.clone()));
        let blob = rust::ed25519_blob(&public.clone().try_into().unwrap()).unwrap();
        let data = signable_data(rng, "ssh-ed25519", &blob);
        let (r1, r2): ([u8; 64], [u8; 64]) = (rng.array(), rng.array());
        use Side::*;
        for (a, b) in [(&old[2], &old[3]), (&new[3], &new[0])] {
            let sig = whole((Blood, a), (Blood, b), Blood, &key_id, &data, &blob, &r1, &r2);
            run.must(i, "a signature under the core's root", sig.is_ok_and(|s| rust::verifies(&public, &data, &s.4)));
        }
        for (a, b) in [(&old[2], &new[0]), (&new[0], &old[2])] {
            let b1 = whole((Blood, a), (Blood, b), Blood, &key_id, &data, &blob, &r1, &r2).map(|s| s.4);
            let r1 = whole((Rust, a), (Rust, b), Rust, &key_id, &data, &blob, &r1, &r2).map(|s| s.4);
            run.must(i, "old and new make nothing", b1 == Err(SIGN_FAILED));
            run.same(i, "old and new", &b1, &r1);
        }
    });
    run.done();
}

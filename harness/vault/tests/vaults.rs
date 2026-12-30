//! Making, unlocking and restoring a vault, and its decoy.
use vulti_core::sharing::{KeyShare, PublicShares};
use vulti_core::unlock::PartialUnlock;
use vulti_core::vault::{UnlockedVault, VaultPublic};
use vv_vault::run::run;
use vv_vault::*;

struct State {
    setups: Vec<Setup>,
    vaults: Vec<Vec<Vault>>,
}

fn state(r: &mut Rng) -> State {
    let setups: Vec<Setup> = (0..2).map(|_| Setup::new(r)).collect();
    let vaults = setups.iter().map(|s| (0..2).map(|_| Vault::create(s.group(), &s.k, r)).collect()).collect();
    State { setups, vaults }
}

/// Runs both sides from the same random bytes; they must take as many.
fn both(t: &mut run::Tally, r: &mut Rng, what: &str, blood: impl FnOnce() -> Answer, rust: impl FnOnce(&mut Rng) -> Answer) -> Answer {
    let (mut rb, mut rr) = (r.clone(), r.clone());
    let b = up::with(&mut rb, blood);
    let a = rust(&mut rr);
    t.same(what, &b, &a);
    if a.is_ok() {
        t.must("the same random bytes taken", rb.next() == rr.next());
    }
    r.next();
    t.count(&match &a {
        Ok((true, _)) => format!("{what}_ok"),
        Ok(_) => format!("{what}_no"),
        Err(c) if *c <= -10000 => format!("{what}_not_enough"),
        Err(c) if *c <= -1000 => format!("{what}_bad_partial"),
        Err(c) => format!("{what}_e{}", -c),
    });
    a
}

fn made(v: &VaultPublic, u: &UnlockedVault, group: &p384::PublicKey, rng: &mut Rng) -> Answer {
    let mut all = vec![serde_json::to_vec(v).unwrap()];
    all.extend(session_pieces(u, group, rng));
    yes(pieces(all))
}

#[test]
fn create_and_decoys() {
    run("create_and_decoys", 11, 4_000, state, |st, r, t| {
        let at = r.below(2) as usize;
        let s = &st.setups[at];
        let group = s.group();
        let sec1 = up::ec(&group);
        let k: [u8; 32] = p256::elliptic_curve::PrimeField::to_repr(&s.k).into();
        let _ = both(t, r, "create", || blood::call(20, 0, &[&sec1, &k]), |r| {
            let (v, u) = VaultPublic::create(&group, &s.k, r).unwrap();
            made(&v, &u, &group, r)
        });
        let v = r.pick(&st.vaults[at]);
        let _ = both(t, r, "create_decoy", || blood::with(36, 0, &v.secret(), &[], &[], &[&sec1]), |r| {
            v.session.create_decoy(&group, r).map(|d| (true, pieces([serde_json::to_vec(&d).unwrap()]))).map_err(|e| code(&e))
        });
        // The decoy, some other vault, or the decoy with something changed.
        let mut d = serde_json::to_value(v.session.create_decoy(&group, r).unwrap()).unwrap();
        spoil(r, &mut d, &st.vaults[1 - at][0]);
        let d: VaultPublic = serde_json::from_value(d).unwrap();
        let dj = serde_json::to_vec(&d).unwrap();
        let _ = both(t, r, "open_decoy", || blood::with(37, 0, &v.secret(), &[], &[], &[&dj, &sec1]), |r| {
            v.session.open_decoy(&d).map(|u| (true, pieces(session_pieces(&u, &group, r)))).map_err(|e| code(&e))
        });
        // A session that does not know k makes none.
        t.same("no k, no decoy", &blood::with(36, 0, &v.m, &[], &[], &[&sec1]), &Err(MALFORMED));
    });
}

/// `v` (a vault's JSON) with nothing or one thing changed, still a vault's.
fn spoil(r: &mut Rng, v: &mut serde_json::Value, other: &Vault) {
    let o = serde_json::to_value(&other.public).unwrap();
    let hexes = ["entry3", "wrapped_m", "retire_pq"];
    match r.below(12) {
        0 => {
            let f = *r.pick(&["entry3", "wrapped_m", "retire_ec", "retire_pq"]);
            v[f] = o[f].clone();
        }
        1 | 2 => {
            // One digit; now and then not one.
            let f = *r.pick(&hexes);
            let mut s = v[f].as_str().unwrap().to_owned().into_bytes();
            let at = if r.one_in(2) { r.below(100.min(s.len() as u64)) } else { r.below(s.len() as u64) } as usize;
            s[at] = *r.pick(b"0123456789abcdefFg");
            v[f] = String::from_utf8(s).unwrap().into();
        }
        3 => {
            let f = *r.pick(&hexes);
            v[f] = v[f].as_str().unwrap().to_uppercase().into();
        }
        4 => {
            let f = *r.pick(&hexes);
            let s = v[f].as_str().unwrap();
            let n = s.len() - 1 - r.below(3) as usize;
            v[f] = s[..n].into();
        }
        5 => {
            let f = *r.pick(&hexes);
            v[f] = format!("{}{}", v[f].as_str().unwrap(), r.pick(&["0", "00", " "])).into();
        }
        6 => {
            // The entry key's point in SEC1's compact form, and other tags.
            let s = format!("{}{}", r.pick(&["05", "04", "02", "03", "00"]), &v["entry3"].as_str().unwrap()[2..]);
            v["entry3"] = s.into();
        }
        7 => {
            // A coefficient of the ML-KEM key at or over its modulus.
            let mut s = v["entry3"].as_str().unwrap().to_owned();
            s.replace_range(100..106, "ffffff");
            v["entry3"] = s.into();
        }
        _ => {}
    }
}

/// A partial of a device that cheats, its challenge right: with s made of its
/// real share but the point another's (only sG = A1 + cV holds), or with
/// another share throughout (only sR = A2 + cP holds). As harness/unlock's.
fn forged(share: &KeyShare, e: &p384::PublicKey, first: bool, r: &mut Rng) -> PartialUnlock {
    let v = serde_json::to_value(share).unwrap();
    let real: p384::Scalar = serde_json::from_value(v["secret"].clone()).unwrap();
    let mut any = || *up::hash_to_scalar(b"any", &[&r.bytes(32)]);
    let (other, k) = (any(), any());
    let times = |p: p384::ProjectivePoint, s: &p384::Scalar| p384::PublicKey::from_affine((p * s).to_affine()).unwrap();
    let (g, e_) = (p384::ProjectivePoint::GENERATOR, e.to_projective());
    let (a1, a2, point) = (times(g, &k), times(e_, &k), times(e_, &other));
    let vs = times(g, &real);
    let c = up::hash_to_scalar(b"vulti/unlock-dleq/v1", &[&[share.id], &up::ec(&vs), &up::ec(e), &up::ec(&point), &up::ec(&a1), &up::ec(&a2)]);
    let s = k + *c * if first { real } else { other };
    // Exactly one of the two equations holds.
    let holds = |s: p384::Scalar, b: p384::ProjectivePoint, a: &p384::PublicKey, y: &p384::PublicKey| b * s == a.to_projective() + y.to_projective() * *c;
    assert_eq!((holds(s, g, &a1, &vs), holds(s, e_, &a2, &point)), (first, !first));
    serde_json::from_value(serde_json::json!({"id": share.id, "epoch": share.public.epoch, "point": point, "proof": {"a1": a1, "a2": a2, "s": s}})).unwrap()
}

#[test]
fn unlock() {
    run("unlock", 12, 6_000, state, |st, r, t| {
        let at = r.below(2) as usize;
        let (s, v) = (&st.setups[at], r.pick(&st.vaults[at]));
        let other = &st.setups[1 - at];
        let group = s.group();
        let (i, j) = *r.pick(&[(0usize, 1usize), (0, 2), (1, 2), (2, 0), (1, 1)]);
        let mut partials: Vec<PartialUnlock> = vec![s.partial(i, &v.public, r), s.partial(j, &v.public, r)];
        let mut ks = vec![(s.shares[i].id, s.shares[i].pq.unwrap()), (s.shares[j].id, s.shares[j].pq.unwrap())];
        let mut shares: PublicShares = s.shares[0].public.clone();
        let mut public = serde_json::to_value(&v.public).unwrap();
        match r.below(18) {
            0 => {
                partials.pop();
            }
            1 => partials.push(s.partial(r.below(3) as usize, &v.public, r)),
            2 => partials[1] = other.partial(j, &v.public, r),
            3 => partials[0].epoch ^= 1,
            4 => partials[1].id = r.below(6) as u8,
            5 => partials[0] = s.partial(i, &r.pick(&st.vaults[1 - at]).public, r),
            6 => ks[0].1 += p256::Scalar::ONE,
            7 => ks[1].0 = r.below(5) as u8,
            8 => {
                ks.pop();
            }
            9 => ks.push((s.shares[3 - i - j.min(3 - i)].id, s.shares[0].pq.unwrap())),
            10 => shares.epoch += 1,
            11 => shares = other.shares[0].public.clone(),
            12 => shares.group_public = other.group(),
            13 | 14 => spoil(r, &mut public, &st.vaults[1 - at][0]),
            15 => partials[1] = forged(&s.shares[j], &v.public.challenge().unwrap(), true, r),
            16 => partials[0] = forged(&s.shares[i], &v.public.challenge().unwrap(), false, r),
            _ => {}
        }
        let public: VaultPublic = serde_json::from_value(public).unwrap();
        let ks_b: Vec<u8> = ks
            .iter()
            .flat_map(|(id, k)| [&[*id][..], &p256::elliptic_curve::PrimeField::to_repr(k)].concat())
            .collect();
        let (pj, sj, uj) = (serde_json::to_vec(&public).unwrap(), serde_json::to_vec(&shares).unwrap(), serde_json::to_vec(&partials).unwrap());
        let g2 = shares.group_public;
        let _ = both(t, r, "unlock", || blood::call(21, 0, &[&pj, &sj, &uj, &ks_b]), |r| {
            public.unlock(&shares, &partials, &ks).map(|u| (true, pieces(session_pieces(&u, &g2, r)))).map_err(|e| code(&e))
        });
        t.same(
            "challenge",
            &blood::call(11, 0, &[&pj]),
            &public.challenge().map(|p| (true, up::ec(&p).to_vec())).map_err(|e| code(&e)),
        );
        // `same_keys` is private to the core: what it says, from the fields.
        let mut q = serde_json::to_value(&v.public).unwrap();
        spoil(r, &mut q, &st.vaults[1 - at][0]);
        let q: VaultPublic = serde_json::from_value(q).unwrap();
        let same = q.entry3 == public.entry3 && q.retire_ec == public.retire_ec && q.retire_pq == public.retire_pq;
        t.same("same_keys", &blood::call(12, 0, &[&pj, &serde_json::to_vec(&q).unwrap()]), &flag(same));
        // `owns` too: it is told by what `backup_header` refuses.
        let owns = !matches!(
            v.session.backup_header(&public, &group, &Default::default(), &[], false, 1, &mut r.clone()),
            Err(vulti_core::Error::OtherVault)
        );
        t.count(if owns { "owned" } else { "not_owned" });
        t.same("owns", &blood::with(43, 0, &v.secret(), &[], &[], &[&pj]), &flag(owns));
    });
}

#[test]
fn restore() {
    run("restore", 13, 3_000, state, |st, r, t| {
        let at = r.below(2) as usize;
        let (s, v) = (&st.setups[at], r.pick(&st.vaults[at]));
        let other = &st.setups[1 - at];
        let (i, j) = *r.pick(&[(0usize, 1usize), (0, 2), (1, 2), (2, 0), (1, 1)]);
        let (mut a, mut b) = (s.shares[i].clone(), s.shares[j].clone());
        let mut wrapped = hex::decode(&v.public.wrapped_m).unwrap();
        match r.below(14) {
            0 => a.pq = None,
            1 => b.pq = None,
            2 => b.pq = Some(b.pq.unwrap() + p256::Scalar::ONE),
            3 => b = other.shares[j].clone(),
            4 => b.public.epoch += 1,
            5 => a.id = r.below(6) as u8,
            6 => wrapped = hex::decode(&st.vaults[1 - at][0].public.wrapped_m).unwrap(),
            7 | 8 => {
                let x = r.below(wrapped.len() as u64) as usize;
                wrapped[x] ^= 1 << r.below(8);
            }
            9 => wrapped.truncate(r.below(99) as usize),
            10 => wrapped.push(0),
            _ => {}
        }
        let (aj, bj) = (serde_json::to_vec(&a).unwrap(), serde_json::to_vec(&b).unwrap());
        let group = a.public.group_public;
        let _ = both(t, r, "restore", || blood::call(22, 0, &[&aj, &bj, &wrapped]), |r| match VaultPublic::restore(&a, &b, &wrapped, r) {
            Ok((v, u)) => made(&v, &u, &group, r),
            Err(e) => Err(code(&e)),
        });
    });
}

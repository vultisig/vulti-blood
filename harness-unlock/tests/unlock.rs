//! blood/unlock against unlock.rs: contributions from the same random bytes,
//! partials of either side combined by both, and everything wrong in turn.
mod common;
use common::*;
use serde_json::Value;
use vun_unlock::*;

/// A threshold key as its devices hold it, made by the core, with a
/// co-signer (id at 0 to 15) known to `public` when there is one.
struct World {
    c: i64,
    ids: Vec<u8>,
    threshold: usize,
    shares: Vec<Vec<u8>>,
    public: Vec<u8>,
    cosigner: Option<u8>,
}

fn world(r: &mut Rng, c: i64) -> World {
    let n = 2 + r.upto(2) as usize;
    let threshold = if r.upto(5) == 0 { n } else { 2 };
    let members = if r.upto(1) == 0 { (1..=n as u8).collect() } else { ids(r, n) };
    let one = 1 + len(c);
    let dealt: Vec<Vec<u8>> = members.iter().map(|d| {
        let s = r.bytes(64 * (threshold + 2));
        rust::dkg_deal(c, *d, threshold as u8, b"w", &s, &members).0.unwrap()
    }).collect();
    let j = array(&dealt.iter().map(|d| d[n * one..].to_vec()).collect::<Vec<_>>());
    let shares: Vec<Vec<u8>> = (0..n).map(|at| {
        let mine: Vec<u8> = dealt.iter().zip(&members).flat_map(|(d, id)| [&[*id][..], &d[at * one + 1..(at + 1) * one]].concat()).collect();
        rust::dkg_finalize(c, members[at], threshold as u8, None, &members, b"w", &j, &mine).unwrap()
    }).collect();
    let v: Value = serde_json::from_slice(&shares[0]).unwrap();
    World { c, ids: members, threshold, public: bytes(&v["public"]), shares, cosigner: None }
}

fn array(all: &[Vec<u8>]) -> Vec<u8> { [&b"["[..], &all.join(&b','), b"]"].concat() }
fn bytes(v: &Value) -> Vec<u8> { serde_json::to_vec(v).unwrap() }
fn value(b: &[u8]) -> Value { serde_json::from_slice(b).unwrap() }

/// A co-signer's share, on the same polynomial: put together in the open.
fn enrol(w: &mut World, id: u8) {
    use p256::elliptic_curve::ff::PrimeField;
    fn of<S: PrimeField>(w: &World, id: u8) -> Vec<u8> {
        let get = |b: &[u8]| { let mut r = S::Repr::default(); r.as_mut().copy_from_slice(b); S::from_repr(r).unwrap() };
        let ids = &w.ids[..w.threshold];
        let mut x = S::ZERO;
        for (i, s) in ids.iter().zip(&w.shares) {
            let own = rust::group(w.c, 11, &bytes(&value(s)["secret"]), &[]).unwrap();
            x += get(&rust::group(w.c, 4, &[*i, id], ids).unwrap()) * get(&own);
        }
        x.to_repr().as_ref().to_vec()
    }
    if w.ids.contains(&id) { return }
    let x = match w.c { 256 => of::<p256::Scalar>(w, id), 384 => of::<p384::Scalar>(w, id), _ => of::<curve25519_dalek::Scalar>(w, id) };
    w.public = rust::with_cosigner(w.c, &w.public, id).unwrap();
    let mut s = value(&w.shares[0]);
    s["id"] = id.into();
    s["secret"] = value(&rust::group(w.c, 10, &x, &[]).unwrap());
    s["public"] = value(&w.public);
    w.shares.push(bytes(&s));
    w.ids.push(id);
    w.cosigner = Some(id);
}

fn a_point(r: &mut Rng, c: i64) -> Vec<u8> {
    rust::group(c, 8, &rust::group(c, 6, &in_range(r, c), &[]).unwrap(), &[]).unwrap()
}
fn a_scalar(r: &mut Rng, c: i64) -> Value { value(&rust::group(c, 10, &in_range(r, c), &[]).unwrap()) }
fn negated(c: i64, p: &Value) -> Value {
    let mut b = rust::group(c, 9, &bytes(p), &[]).unwrap();
    if c == 25519 { b[31] ^= 0x80 } else { b[0] ^= 1 }
    value(&rust::group(c, 8, &b, &[]).unwrap())
}

fn split(t: &mut Run) {
    if let Ok(s) = std::env::var("VUN_SPLIT") {
        let (k, n) = s.split_once('/').unwrap();
        let (k, n): (u64, u64) = (k.parse().unwrap(), n.parse().unwrap());
        let (from, to) = (t.cases * k / n, t.cases * (k + 1) / n);
        t.first += from;
        t.cases = to - from;
    }
}

/// The world of case `i`: a new one every 25.
fn at<'a>(t: &Run, w: &'a mut Option<(u64, World)>, i: u64, c: i64) -> &'a World {
    let id = i / 25;
    if w.as_ref().map(|w| w.0) != Some(id) {
        let mut r = t.rng(u64::MAX - id);
        let mut x = world(&mut r, c);
        if r.upto(1) == 0 { enrol(&mut x, 6 + r.upto(9) as u8) }
        *w = Some((id, x));
    }
    &w.as_ref().unwrap().1
}

/// Whole unlocks: `threshold` devices, a co-signer among them at times, each
/// contribute by both sides; both sides combine a mix of the two; what comes
/// out is x·R.
fn whole(c: i64) {
    let mut t = Run::new(&format!("unlock-{c}"), 25_000);
    split(&mut t);
    let mut w = None;
    for i in t.all() {
        let w = at(&t, &mut w, i, c);
        let mut r = t.rng(i);
        // R = e·G, so that x·R = e·(x·G).
        let e = in_range(&mut r, c);
        let ephemeral = rust::group(c, 8, &rust::group(c, 6, &e, &[]).unwrap(), &[]).unwrap();
        let mut who: Vec<usize> = (0..w.ids.len()).collect();
        while who.len() > w.threshold { let k = r.upto(who.len() as u64 - 1) as usize; who.remove(k); }
        if r.upto(1) == 0 { who.reverse() }
        if who.iter().any(|k| Some(w.ids[*k]) == w.cosigner) { t.count("a co-signer took part") }
        let mut partials = vec![];
        for k in who {
            let s = stream(&mut r, c, 1, 60);
            let b = blood::partial(c, &w.shares[k], &ephemeral, &s);
            let q = rust::partial(c, &w.shares[k], &ephemeral, &s);
            t.drawn(i, "partial_unlock", &b, &q);
            let p = if r.upto(1) == 0 { b.0 } else { q.0 };
            // A nonce of zero was drawn: BadPoint. That device tries again.
            partials.push(p.unwrap_or_else(|_| rust::partial(c, &w.shares[k], &ephemeral, &r.bytes(256)).0.unwrap()));
        }
        // More than are needed: the rest are not looked at.
        if r.upto(7) == 0 { let p = partials[0].clone(); partials.push(p) }
        let p = array(&partials);
        let (b, q) = (blood::combine(c, &w.public, &ephemeral, &p), rust::combine(c, &w.public, &ephemeral, &p));
        t.same(i, "combine", &b, &q);
        if r.upto(9) == 0 {
            t.count("the point is x R");
            assert!(q.is_ok(), "case {i}: an honest unlock refused");
            assert_eq!(times(c, &value(&w.public)["group_public"], &e), value(&q.unwrap()), "case {i}");
        }
    }
    t.finish();
}
/// k P of a point's JSON, by the curve's crate.
fn times(c: i64, p: &Value, k: &[u8]) -> Value {
    use p256::elliptic_curve::ff::PrimeField;
    let k = k.to_vec();
    match c {
        256 => {
            let p: p256::PublicKey = serde_json::from_value(p.clone()).unwrap();
            let k = p256::Scalar::from_repr(<[u8; 32]>::try_from(k).unwrap().into()).unwrap();
            serde_json::to_value(p256::PublicKey::from_affine((p.to_projective() * k).to_affine()).unwrap()).unwrap()
        }
        384 => {
            let p: p384::PublicKey = serde_json::from_value(p.clone()).unwrap();
            let k = p384::Scalar::from_repr(<[u8; 48]>::try_from(k).unwrap().into()).unwrap();
            serde_json::to_value(p384::PublicKey::from_affine((p.to_projective() * k).to_affine()).unwrap()).unwrap()
        }
        _ => {
            let b: [u8; 32] = rust::group(c, 9, &bytes(p), &[]).unwrap().try_into().unwrap();
            let p = curve25519_dalek::edwards::CompressedEdwardsY(b).decompress().unwrap();
            let q = p * curve25519_dalek::Scalar::from_canonical_bytes(k.try_into().unwrap()).unwrap();
            value(&rust::group(c, 8, q.compress().as_bytes(), &[]).unwrap())
        }
    }
}
#[test]
fn whole_p256() { whole(256) }
#[test]
fn whole_p384() { whole(384) }
#[test]
fn whole_ed() { whole(25519) }

/// Everything wrong in turn, sometimes two at once: the same error, naming
/// the same device.
fn tampered(c: i64) {
    let mut t = Run::new(&format!("tampered-{c}"), 100_000);
    split(&mut t);
    let mut w = None;
    let mut honest: Option<(u64, Vec<u8>, Vec<Value>)> = None;
    for i in t.all() {
        let w = at(&t, &mut w, i, c);
        let mut r = t.rng(i);
        if honest.as_ref().map(|h| h.0) != Some(i / 25) {
            let mut r = t.rng(u64::MAX / 2 - i / 25);
            let e = a_point(&mut r, c);
            let p = (0..w.ids.len()).map(|k| value(&rust::partial(c, &w.shares[k], &e, &r.bytes(256)).0.unwrap())).collect();
            honest = Some((i / 25, e, p));
        }
        let (_, e, all) = honest.as_ref().unwrap();
        if r.upto(4) == 0 { contribution(&mut t, i, &mut r, w, e); continue }
        let mut e = e.clone();
        let mut p: Vec<Value> = all.clone();
        let mut q = value(&w.public);
        let from = r.upto(p.len() as u64 - 1) as usize;
        p.rotate_left(from);
        for _ in 0..1 + (r.upto(3) == 0) as u8 {
            // Mostly one that is looked at.
            let k = r.upto(w.threshold as u64 - 1) as usize % p.len().max(1);
            let what = match r.upto(20) {
                _ if p.is_empty() => "no partials",
                0 => { p.truncate(r.upto(p.len() as u64) as usize); "fewer partials" }
                1 => { let x = p[k].clone(); let at = r.upto(p.len() as u64) as usize; p.insert(at, x); "a partial twice" }
                2 => { p[k]["id"] = r.upto(16).into(); "from another id" }
                3 => { p[k]["epoch"] = (*r.pick(&[1u32, u32::MAX])).into(); "of another epoch" }
                4 => { p[k]["point"] = value(&a_point(&mut r, c)); "another point" }
                5 => { p[k]["point"] = negated(c, &p[k]["point"]); "the point negated" }
                6 => { let x = *r.pick(&["a1", "a2"]); p[k]["proof"][x] = value(&a_point(&mut r, c)); "another A1 or A2" }
                7 => { let x = p[k]["proof"]["a1"].take(); p[k]["proof"]["a1"] = p[k]["proof"]["a2"].take(); p[k]["proof"]["a2"] = x; "A1 and A2 swapped" }
                8 => { let x = *r.pick(&["a1", "a2"]); p[k]["proof"][x] = negated(c, &p[k]["proof"][x]); "A1 or A2 negated" }
                9 => { p[k]["proof"]["s"] = a_scalar(&mut r, c); "another s" }
                10 => { let j = r.upto(p.len() as u64 - 1) as usize; let x = p[j]["proof"].clone(); p[k]["proof"] = x; "another's proof" }
                11 => { e = a_point(&mut r, c); "another ephemeral" }
                12 => { q["threshold"] = r.upto(5).into(); "the threshold" }
                13 => { q["epoch"] = (*r.pick(&[1u32, u32::MAX])).into(); "the epoch" }
                14 => { let id = p[k]["id"].to_string(); for m in ["verification_shares", "cosigners"] { if let Some(m) = q[m].as_object_mut() { m.remove(&id); } } "a verification share gone" }
                15 => { let id = p[k]["id"].to_string(); if !q["verification_shares"][&id].is_null() { q["verification_shares"][&id] = negated(c, &q["verification_shares"][&id]) } "a verification share negated" }
                // A co-signer with a member's id: the member's share counts.
                16 => { let id = p[k]["id"].to_string(); let x = value(&a_point(&mut r, c)); if q["cosigners"].is_null() { q["cosigners"] = Value::Object(Default::default()) } q["cosigners"][&id] = x; "a co-signer of the same id" }
                // Forged with care: each satisfies one of the two equations.
                18 | 19 => {
                    let id = p[k]["id"].as_u64().unwrap() as u8;
                    if let Some(j) = w.ids.iter().position(|x| *x == id) {
                        let first = r.upto(1) == 0;
                        p[k] = forged(&mut r, c, &w.shares[j], &e, first);
                        if first { "forged: only the first equation holds" } else { "forged: only the second equation holds" }
                    } else { "from another id" }
                }
                17 => { q["group_public"] = negated(c, &q["group_public"]); "the group's key (not looked at)" }
                _ => { p.reverse(); "in another order" }
            };
            t.count(&format!("  {what}"));
        }
        let p = array(&p.iter().map(bytes).collect::<Vec<_>>());
        let q = bytes(&q);
        t.same(i, "combine", &blood::combine(c, &q, &e, &p), &rust::combine(c, &q, &e, &p));
    }
    t.finish();
}

/// A partial of a device that cheats, its challenge right: with s made of its
/// real share but the point another (only sG = A1 + cV holds), or with
/// another share throughout (only sR = A2 + cP holds).
fn forged(r: &mut Rng, c: i64, share: &[u8], e: &[u8], first: bool) -> Value {
    use p256::elliptic_curve::ff::PrimeField;
    fn s_of<S: PrimeField>(k: &[u8], c: &[u8], x: &[u8]) -> Vec<u8> {
        let get = |b: &[u8]| { let mut r = S::Repr::default(); r.as_mut().copy_from_slice(b); S::from_repr(r).unwrap() };
        (get(k) + get(c) * get(x)).to_repr().as_ref().to_vec()
    }
    let v = value(share);
    let id = v["id"].as_u64().unwrap() as u8;
    let enc = |p: &Value| rust::group(c, 9, &bytes(p), &[]).unwrap();
    let ephemeral = value(e);
    let base = generator(c);
    let real = rust::group(c, 11, &bytes(&v["secret"]), &[]).unwrap();
    let other = in_range(r, c);
    let k = in_range(r, c);
    let (a1, a2, point) = (times(c, &base, &k), times(c, &ephemeral, &k), times(c, &ephemeral, &other));
    // The device's own verification share, a member's or a co-signer's.
    let vs = [&v["public"]["verification_shares"], &v["public"]["cosigners"]].iter().find_map(|m| m.get(id.to_string()).cloned()).unwrap();
    let mut parts = vec![1, 0, 0, 0, id];
    for p in [&vs, &ephemeral, &point, &a1, &a2] { let b = enc(p); parts.extend((b.len() as u32).to_le_bytes()); parts.extend(b); }
    let h = challenge(c, &parts);
    let x = if first { &real } else { &other };
    let s = match c { 256 => s_of::<p256::Scalar>(&k, &h, x), 384 => s_of::<p384::Scalar>(&k, &h, x), _ => s_of::<curve25519_dalek::Scalar>(&k, &h, x) };
    serde_json::json!({"id": id, "epoch": v["public"]["epoch"], "point": point, "proof": {"a1": a1, "a2": a2, "s": value(&rust::group(c, 10, &s, &[]).unwrap())}})
}
fn challenge(c: i64, parts: &[u8]) -> Vec<u8> { rust::group(c, 5, b"vulti/unlock-dleq/v1", parts).unwrap() }

/// The forgeries are what they say: with the right point the first kind is
/// honest, and with the real share the second is.
#[test]
fn forgeries_are_careful() {
    for c in [256, 384, 25519] {
        let t = Run::new("forgeries", 1);
        for i in 0..20 {
            let mut r = t.rng(i);
            let w = world(&mut r, c);
            let e = a_point(&mut r, c);
            for first in [true, false] {
                let p = forged(&mut r, c, &w.shares[0], &e, first);
                let id = w.ids[0];
                let holds = |g: &Value, y: &Value, a: &Value| {
                    // s g = a + c y, by (s g) and the crate's own sum.
                    let s = rust::group(c, 11, &bytes(&p["proof"]["s"]), &[]).unwrap();
                    let vs = &value(&w.public)["verification_shares"][id.to_string()];
                    let mut parts = vec![1, 0, 0, 0, id];
                    for q in [vs, &value(&e), &p["point"], &p["proof"]["a1"], &p["proof"]["a2"]] { let b = rust::group(c, 9, &bytes(q), &[]).unwrap(); parts.extend((b.len() as u32).to_le_bytes()); parts.extend(b); }
                    times(c, g, &s) == sum(c, a, &times(c, y, &challenge(c, &parts)))
                };
                let g = generator(c);
                let one = holds(&g, &value(&w.public)["verification_shares"][id.to_string()], &p["proof"]["a1"]);
                let two = holds(&value(&e), &p["point"], &p["proof"]["a2"]);
                assert_eq!((one, two), (first, !first), "curve {c}");
            }
        }
    }
}
fn generator(c: i64) -> Value { let mut b = vec![0; len(c)]; let at = if c == 25519 { 0 } else { len(c) - 1 }; b[at] = 1; value(&rust::group(c, 8, &rust::group(c, 6, &b, &[]).unwrap(), &[]).unwrap()) }
fn sum(c: i64, a: &Value, b: &Value) -> Value {
    match c {
        256 => { let (a, b): (p256::PublicKey, p256::PublicKey) = (serde_json::from_value(a.clone()).unwrap(), serde_json::from_value(b.clone()).unwrap()); serde_json::to_value(p256::PublicKey::from_affine((a.to_projective() + b.to_projective()).to_affine()).unwrap()).unwrap() }
        384 => { let (a, b): (p384::PublicKey, p384::PublicKey) = (serde_json::from_value(a.clone()).unwrap(), serde_json::from_value(b.clone()).unwrap()); serde_json::to_value(p384::PublicKey::from_affine((a.to_projective() + b.to_projective()).to_affine()).unwrap()).unwrap() }
        _ => { let g = |v: &Value| curve25519_dalek::edwards::CompressedEdwardsY(rust::group(c, 9, &bytes(v), &[]).unwrap().try_into().unwrap()).decompress().unwrap(); value(&rust::group(c, 8, (g(a) + g(b)).compress().as_bytes(), &[]).unwrap()) }
    }
}

fn contribution(t: &mut Run, i: u64, r: &mut Rng, w: &World, e: &[u8]) {
    let c = w.c;
    let mut k = value(r.pick(&w.shares[..]));
    let mut s = stream(r, c, 1, 2);
    match r.upto(6) {
        0 => { k["id"] = r.upto(16).into(); t.count("  a share of another id") }
        1 => { k["secret"] = value(&rust::group(c, 10, &vec![0; len(c)], &[]).unwrap()); t.count("  a share of zero") }
        2 => { let id = k["id"].to_string(); k["public"]["verification_shares"].as_object_mut().unwrap().remove(&id); t.count("  no verification share of its own") }
        3 => { s.truncate(r.upto(s.len() as u64) as usize); t.count("  too few random bytes") }
        4 => { k["public"]["epoch"] = u32::MAX.into(); t.count("  the last epoch") }
        5 => { k["secret"] = a_scalar(r, c); t.count("  another secret") }
        _ => {}
    }
    let k = bytes(&k);
    t.drawn(i, "partial_unlock", &blood::partial(c, &k, e, &s), &rust::partial(c, &k, e, &s));
}
#[test]
fn tampered_p256() { tampered(256) }
#[test]
fn tampered_p384() { tampered(384) }
#[test]
fn tampered_ed() { tampered(25519) }

fn json(c: i64) {
    let mut t = Run::new(&format!("json-{c}"), 100_000);
    split(&mut t);
    for i in t.all() {
        let mut r = t.rng(i);
        let v = serde_json::json!({
            "id": r.upto(255), "epoch": if r.upto(3) == 0 { u32::MAX as u64 } else { r.upto(9) }, "point": value(&a_point(&mut r, c)),
            "proof": {"a1": value(&a_point(&mut r, c)), "a2": value(&a_point(&mut r, c)), "s": a_scalar(&mut r, c)},
        });
        let text = bytes(&v);
        t.same(i, "a PartialUnlock", &blood::json(c, &text), &rust::json(c, &text));
        let odd = if r.upto(5) == 0 {
            t.count("  as an array");
            let mut p: Vec<Value> = ["a1", "a2", "s"].iter().map(|n| v["proof"][n].clone()).collect();
            if r.upto(3) == 0 { p.pop(); }
            let mut a = vec![v["id"].clone(), v["epoch"].clone(), v["point"].clone(), if r.upto(1) == 0 { p.into() } else { v["proof"].clone() }];
            match r.upto(5) { 0 => { a.pop(); } 1 => a.push(0.into()), _ => {} }
            bytes(&a.into())
        } else { let mut m = mutate(&mut r, &text); if r.upto(3) == 0 { m = mutate(&mut r, &m) } m };
        t.same(i, "changed", &blood::json(c, &odd), &rust::json(c, &odd));
    }
    t.finish();
}
#[test]
fn json_p256() { json(256) }
#[test]
fn json_p384() { json(384) }
#[test]
fn json_ed() { json(25519) }

/// The core's stored bytes (known_answers.json, of an earlier build): the
/// P-384 partials verify and combine to the stored point, and are written
/// again as they are.
#[test]
fn known_answers() {
    let v = value(&std::fs::read(concat!(env!("VULTI_CORE_DIR"), "/tests/known_answers.json")).unwrap());
    // The ephemeral key known_answers.rs uses.
    let e = rust::group(384, 8, &rust::group(384, 6, &[9; 48], &[]).unwrap(), &[]).unwrap();
    let partials = v["partials3"].as_str().unwrap();
    let share = value(v["p384"]["shares"]["1"].as_str().unwrap().as_bytes());
    let got = blood::combine(384, &bytes(&share["public"]), &e, partials.as_bytes());
    assert!(got.as_deref() == Ok(v["combined3"].as_str().unwrap().as_bytes()), "another point: {:?}", got.err());
    // Each partial as it was written: cut out of the array's text.
    let inner = &partials[1..partials.len() - 1];
    let cut = inner.find("}},{").unwrap() + 2;
    for p in [&inner[..cut], &inner[cut + 1..]] {
        assert!(blood::json(384, p.as_bytes()).as_deref() == Ok(p.as_bytes()));
    }
}

/// hash_pins.rs `Fixed`: SplitMix64. What it fills is always a multiple of 8
/// bytes here, so it is one stream.
struct Fixed(u64);
impl rand_core::TryRng for Fixed {
    type Error = core::convert::Infallible;
    fn try_next_u32(&mut self) -> Result<u32, Self::Error> { Ok(self.try_next_u64()? as u32) }
    fn try_next_u64(&mut self) -> Result<u64, Self::Error> {
        self.0 = self.0.wrapping_add(0x9e37_79b9_7f4a_7c15);
        let mut z = self.0;
        z = (z ^ (z >> 30)).wrapping_mul(0xbf58_476d_1ce4_e5b9);
        z = (z ^ (z >> 27)).wrapping_mul(0x94d0_49bb_1331_11eb);
        Ok(z ^ (z >> 31))
    }
    fn try_fill_bytes(&mut self, dst: &mut [u8]) -> Result<(), Self::Error> {
        for part in dst.chunks_mut(8) { let n = self.try_next_u64()?.to_le_bytes(); part.copy_from_slice(&n[..part.len()]); }
        Ok(())
    }
}
impl rand_core::TryCryptoRng for Fixed {}
fn stream_of(seed: u64, n: usize) -> Vec<u8> {
    let mut v = vec![0; n];
    rand_core::TryRng::try_fill_bytes(&mut Fixed(seed), &mut v).unwrap();
    v
}

/// hash_pins.rs `Pins`: length, and FNV-1a of 128 bits.
fn pin(b: &[u8]) -> String {
    let h = b.iter().fold(0x6c62_272e_07bb_0142_62b8_2175_6295_c58d_u128, |h, b| (h ^ u128::from(*b)).wrapping_mul(0x0000_0000_0100_0000_0000_0000_0000_013b));
    format!("{} bytes, {h:032x}", b.len())
}

/// The three key generations hash_pins.rs makes before it unlocks, to know
/// where in the stream the unlock is.
fn dealt(c: i64, s: &[u8], at: &mut usize) -> (Vec<u8>, Vec<Vec<u8>>) {
    let one = 1 + len(c);
    let d: Vec<Vec<u8>> = (1..=3).map(|m| {
        let (o, used) = rust::dkg_deal(c, m, 2, b"hash-pins", &s[*at..], &[1, 2, 3]);
        *at += used as usize;
        o.unwrap()
    }).collect();
    let j = array(&d.iter().map(|d| d[3 * one..].to_vec()).collect::<Vec<_>>());
    let shares = (0..3).map(|k| {
        let mine: Vec<u8> = d.iter().zip(1u8..).flat_map(|(d, i)| [&[i][..], &d[k * one + 1..(k + 1) * one]].concat()).collect();
        rust::dkg_finalize(c, k as u8 + 1, 2, None, &[1, 2, 3], b"hash-pins", &j, &mine).unwrap()
    }).collect();
    (j, shares)
}

/// The pin "partial unlock" of the core's tests/hash_pins.rs, made by Blood.
#[test]
fn hash_pins() {
    let src = std::fs::read_to_string(concat!(env!("VULTI_CORE_DIR"), "/tests/hash_pins.rs")).unwrap();
    let want = |name: &str| src.split(&format!("\"{name}\",")).nth(1).unwrap().split('"').nth(1).unwrap().to_owned();
    let s = stream_of(2, 1 << 14);
    let mut at = 0;
    for (c, name) in [(256, "dealings, P-256"), (384, "dealings, P-384"), (25519, "dealings, Ed25519")] {
        assert_eq!(pin(&dealt(c, &s, &mut at).0), want(name));
    }
    // `vault(3)`: its shares, and the vault they are the key of.
    let s3 = stream_of(3, 1 << 12);
    let mut at3 = 0;
    let (_, shares) = dealt(384, &s3, &mut at3);
    let mut rng = Fixed(3);
    rand_core::TryRng::try_fill_bytes(&mut rng, &mut vec![0; at3]).unwrap();
    let k = p256::Scalar::from(0x5eed_u64 + 3);
    let _ = vulti_core::pq_share::deal(&k, 2, &[1, 2, 3], &mut rng).unwrap();
    let group: p384::PublicKey = serde_json::from_value(value(&shares[0])["public"]["group_public"].clone()).unwrap();
    let (vault, _) = vulti_core::vault::VaultPublic::create(&group, &k, &mut rng).unwrap();
    let e = serde_json::to_vec(&vault.challenge().unwrap()).unwrap();
    let got = blood::partial(384, &shares[1], &e, &s[at..]).0.unwrap();
    assert_eq!(pin(&got), want("partial unlock"));
}

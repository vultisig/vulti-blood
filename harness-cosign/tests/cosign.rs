//! blood/cosign against cosign.rs: whole enrollments, the two members and the
//! co-signer partly Blood and partly Rust, parts sealed and opened, proofs of
//! holding a share, and everything wrong in turn.
mod common;
use common::*;
use serde_json::Value;
use vco_cosign::*;

/// A 2-of-n vault key as its members hold it, `k` beside it, made by the core.
struct World {
    ids: Vec<u8>,
    shares: Vec<Vec<u8>>,
    public: Vec<u8>,
    /// The co-signer's device key (P-256): what it is asked by, and its half
    /// that is public.
    ctx: u64,
    key: Vec<u8>,
}

fn world(r: &mut Rng) -> World {
    use p256::elliptic_curve::ff::PrimeField;
    let n = 2 + r.upto(2) as usize;
    // Devices 1 to 3 and keys 4 and 5, as the app has them; or any ids, some
    // of them a co-signer's.
    let members: Vec<u8> = if r.upto(3) != 0 { let mut v = vec![1u8, 2, 3, 4, 5]; while v.len() > n { let k = r.upto(v.len() as u64 - 1) as usize; v.remove(k); } v } else { ids(r, n) };
    let one = 49;
    let dealt: Vec<Vec<u8>> = members.iter().map(|d| rust::dkg_deal(384, *d, 2, b"w", &r.bytes(256), &members).0.unwrap()).collect();
    let j = array(&dealt.iter().map(|d| d[n * one..].to_vec()).collect::<Vec<_>>());
    let k = p256::Scalar::from_repr(<[u8; 32]>::try_from(in_range(r, 256)).unwrap().into()).unwrap();
    let ks = vulti_core::pq_share::deal(&k, 2, &members, &mut Fixed(r.u64())).unwrap();
    let shares: Vec<Vec<u8>> = (0..n).map(|at| {
        let mine: Vec<u8> = dealt.iter().zip(&members).flat_map(|(d, id)| [&[*id][..], &d[at * one + 1..(at + 1) * one]].concat()).collect();
        let mut v = value(&rust::dkg_finalize(384, members[at], 2, None, &members, b"w", &j, &mine).unwrap());
        v["pq"] = serde_json::to_value(ks[&members[at]]).unwrap();
        v["public"]["epoch"] = if r.upto(3) == 0 { u32::MAX as u64 } else { r.upto(3) }.into();
        bytes(&v)
    }).collect();
    let mut shares: Vec<Value> = shares.iter().map(|s| value(s)).collect();
    let epoch = shares[0]["public"]["epoch"].clone();
    for s in &mut shares { s["public"]["epoch"] = epoch.clone() }
    let secret = in_range(r, 256);
    let ctx = host::add(host::Key::Software(secret.clone().try_into().unwrap()));
    World { ids: members, public: bytes(&shares[0]["public"]), shares: shares.iter().map(bytes).collect(), ctx, key: rust::group(256, 6, &secret, &[]).unwrap() }
}

fn array(all: &[Vec<u8>]) -> Vec<u8> { [&b"["[..], &all.join(&b','), b"]"].concat() }
fn bytes(v: &Value) -> Vec<u8> { serde_json::to_vec(v).unwrap() }
fn value(b: &[u8]) -> Value { serde_json::from_slice(b).unwrap() }
fn a_point(r: &mut Rng) -> Value { value(&rust::group(384, 8, &rust::group(384, 6, &in_range(r, 384), &[]).unwrap(), &[]).unwrap()) }
fn a_scalar(r: &mut Rng, c: i64) -> Value { value(&rust::group(c, 10, &in_range(r, c), &[]).unwrap()) }
fn negated(p: &Value) -> Value {
    let mut b = rust::group(384, 9, &bytes(p), &[]).unwrap();
    b[0] ^= 1;
    value(&rust::group(384, 8, &b, &[]).unwrap())
}
/// Blood's answer or Rust's, at chance.
fn either(r: &mut Rng, b: Out, k: Out) -> Out { if r.upto(1) == 0 { b } else { k } }

fn split(t: &mut Run) {
    if let Ok(s) = std::env::var("VCO_SPLIT") {
        let (k, n) = s.split_once('/').unwrap();
        let (k, n): (u64, u64) = (k.parse().unwrap(), n.parse().unwrap());
        let (from, to) = (t.cases * k / n, t.cases * (k + 1) / n);
        t.first += from;
        t.cases = to - from;
    }
}

/// The world of case `i`: a new one every 25.
fn at<'a>(t: &Run, w: &'a mut Option<(u64, World)>, i: u64) -> &'a World {
    let id = i / 25;
    if w.as_ref().map(|w| w.0) != Some(id) { *w = Some((id, world(&mut t.rng(u64::MAX - id)))) }
    &w.as_ref().unwrap().1
}

/// The two shares put together at zero, on the curve `c`, from `field` of
/// each share: x or k.
fn at_zero(c: i64, field: &str, shares: &[&[u8]]) -> Vec<u8> {
    use p256::elliptic_curve::ff::PrimeField;
    fn of<S: PrimeField>(c: i64, field: &str, shares: &[&[u8]]) -> Vec<u8> {
        let get = |b: &[u8]| { let mut r = S::Repr::default(); r.as_mut().copy_from_slice(b); S::from_repr(r).unwrap() };
        let v: Vec<Value> = shares.iter().map(|s| value(s)).collect();
        let ids: Vec<u8> = v.iter().map(|v| v["id"].as_u64().unwrap() as u8).collect();
        let mut k = S::ZERO;
        for v in &v { k += get(&rust::group(c, 3, &[v["id"].as_u64().unwrap() as u8], &ids).unwrap()) * get(&rust::group(c, 11, &bytes(&v[field]), &[]).unwrap()) }
        k.to_repr().as_ref().to_vec()
    }
    if c == 384 { of::<p384::Scalar>(c, field, shares) } else { of::<p256::Scalar>(c, field, shares) }
}

/// Enrollment from end to end.
#[test]
fn whole_enrollment() {
    let mut t = Run::new("enrollment", 40_000);
    split(&mut t);
    let mut w = None;
    for i in t.all() {
        let w = at(&t, &mut w, i);
        let mut r = t.rng(i);
        let mut public = w.public.clone();
        // Co-signers there already.
        for _ in 0..r.upto(2) {
            let id = 6 + r.upto(9) as u8;
            let (b, k) = (blood::with_cosigner(&public, id), rust::with_cosigner(&public, id));
            t.same(i, "with_cosigner", &b, &k);
            if let Ok(q) = either(&mut r, b, k) { public = q }
        }
        t.code(i, "next_id", blood::next_id(&public), rust::next_id(&public));
        let Ok(id) = u8::try_from(rust::next_id(&public)) else { continue };
        let a = r.upto(w.ids.len() as u64 - 1) as usize;
        let b = (a + 1 + r.upto(w.ids.len() as u64 - 2) as usize) % w.ids.len();
        let pair = [w.ids[a], w.ids[b]];
        let seed: [u8; 32] = r.bytes(32).try_into().unwrap();
        let mut parts = vec![];
        for k in [a, b] {
            let mut s = value(&w.shares[k]);
            s["public"] = value(&public);
            let s = bytes(&s);
            let (x, y) = (blood::enroll_part(&s, &pair, id, &seed), rust::enroll_part(&s, &pair, id, &seed));
            t.same(i, "enroll_part", &x, &y);
            let Ok(p) = either(&mut r, x, y) else { continue };
            // Half the time by way of a sealed part.
            if r.upto(1) == 0 { parts.push(p); continue }
            let random = stream(&mut r, 256, 1, 200);
            let (x, y) = (blood::seal_part(&p, &w.key, &random), rust::seal_part(&p, &w.key, &random));
            t.drawn(i, "seal_part", &x, &y);
            let Ok(blob) = either(&mut r, x.0, y.0) else { parts.push(p); continue };
            let calls = host::calls(w.ctx);
            let x = blood::open_part(w.ctx, &w.key, &blob);
            assert_eq!(host::calls(w.ctx), calls + 1, "case {i}: the device key is asked once");
            let y = rust::open_part(w.ctx, &w.key, &blob);
            t.same(i, "open_part", &x, &y);
            assert!(y.as_ref() == Ok(&p), "case {i}: another part came out");
            parts.push(y.unwrap());
        }
        if parts.len() != 2 { t.count("no two parts (the new id is a member's)"); continue }
        let p = array(&parts);
        let (x, y) = (blood::enroll_finish(id, &public, &p), rust::enroll_finish(id, &public, &p));
        t.same(i, "enroll_finish", &x, &y);
        let Ok(new) = either(&mut r, x, y) else { continue };
        if r.upto(9) == 0 {
            // With any member it makes the vault's x and k.
            let m = r.upto(w.ids.len() as u64 - 1) as usize;
            let x = at_zero(384, "secret", &[&new, &w.shares[m]]);
            assert_eq!(value(&rust::group(384, 8, &rust::group(384, 6, &x, &[]).unwrap(), &[]).unwrap()), value(&public)["group_public"], "case {i}");
            assert_eq!(at_zero(256, "pq", &[&new, &w.shares[m]]), at_zero(256, "pq", &[&w.shares[a], &w.shares[b]]), "case {i}");
            t.count("with a member it makes x and k");
        }
        let q = bytes(&value(&new)["public"]);
        t.same(i, "with_cosigner", &blood::with_cosigner(&public, id), &rust::with_cosigner(&public, id));
        assert!(rust::with_cosigner(&public, id).as_ref().map(|q| value(q)) == Ok(value(&q)), "case {i}: a member works out other public shares");
        let gone = if r.upto(1) == 0 { id } else { r.upto(16) as u8 };
        t.same(i, "without_cosigner", &blood::without_cosigner(&q, gone), &rust::without_cosigner(&q, gone));
        // A member proves its share to the co-signer.
        let n = r.upto(80) as usize;
        let context = r.bytes(n);
        let random = stream(&mut r, 384, 1, 200);
        let (x, y) = (blood::prove_holds(&w.shares[a], &context, &random), rust::prove_holds(&w.shares[a], &context, &random));
        t.drawn(i, "prove_holds", &x, &y);
        let Ok(proof) = either(&mut r, x.0, y.0) else { continue };
        t.code(i, "verify_holds", blood::verify_holds(&q, &proof, &context), rust::verify_holds(&q, &proof, &context));
        assert_eq!(rust::verify_holds(&q, &proof, &context), 1);
    }
    t.finish();
}

/// Every argument of every step wrong in turn, sometimes two at once.
#[test]
fn tampered() {
    let mut t = Run::new("tampered", 200_000);
    split(&mut t);
    let mut w = None;
    for i in t.all() {
        let w = at(&t, &mut w, i);
        let mut r = t.rng(i);
        match r.upto(9) {
            0 | 1 | 2 => part_args(&mut t, i, &mut r, w),
            3 | 4 | 5 => finish_args(&mut t, i, &mut r, w),
            6 => public_args(&mut t, i, &mut r, w),
            7 => sealed_args(&mut t, i, &mut r, w),
            _ => holds_args(&mut t, i, &mut r, w),
        }
    }
    t.finish();
}

/// Public shares with something wrong.
fn spoil(t: &mut Run, r: &mut Rng, q: &mut Value) {
    let id = *r.pick(&[1u8, 2, 3, 4, 5, 6, 7, 15]);
    let what = match r.upto(7) {
        0 => { q["threshold"] = r.upto(4).into(); "the threshold" }
        1 => { q["epoch"] = r.upto(5).into(); "the epoch" }
        2 => { q["verification_shares"].as_object_mut().unwrap().remove(&id.to_string()); "a verification share gone" }
        3 => { let p = a_point(r); q["verification_shares"][id.to_string()] = p; "a verification share another, or one more" }
        4 => { let p = a_point(r); if q["cosigners"].is_null() { q["cosigners"] = Value::Object(Default::default()) } q["cosigners"][id.to_string()] = p; "a co-signer more" }
        5 => { let mut m = serde_json::Map::new(); for k in 6..16 { m.insert(k.to_string(), a_point(r)); } q["cosigners"] = m.into(); "every co-signer id taken" }
        6 => { let k = q["verification_shares"].as_object().unwrap().keys().next().cloned(); if let Some(k) = k { q["verification_shares"][&k] = negated(&q["verification_shares"][&k]) } "a verification share negated" }
        _ => { q["group_public"] = a_point(r); "the group's key (not looked at)" }
    };
    t.count(&format!("  {what}"));
}

fn an_id(r: &mut Rng) -> u8 { match r.upto(3) { 0 => r.upto(255) as u8, 1 => 5 + r.upto(1) as u8 * 11, _ => 6 + r.upto(9) as u8 } }

fn part_args(t: &mut Run, i: u64, r: &mut Rng, w: &World) {
    let mut s = value(r.pick(&w.shares[..]));
    let own = s["id"].as_u64().unwrap() as u8;
    let mut p = vec![own, *r.pick(&w.ids)];
    if r.upto(1) == 0 { p.reverse() }
    let mut id = 6 + r.upto(9) as u8;
    let seed = match r.upto(9) { 0 => [0; 32], _ => r.bytes(32).try_into().unwrap() };
    for _ in 0..r.upto(2) {
        match r.upto(8) {
            0 => { id = an_id(r); t.count("  the new id") }
            1 => { p.pop(); t.count("  one participant") }
            2 => { p.push(*r.pick(&w.ids)); t.count("  three participants") }
            3 => { let k = r.upto(p.len() as u64) as usize; if k < p.len() { p[k] = r.upto(16) as u8 } t.count("  a participant another") }
            4 => { s.as_object_mut().unwrap().remove("pq"); t.count("  no k beside the share") }
            5 => { s["id"] = r.upto(16).into(); t.count("  the share of another id") }
            6 => { s["secret"] = a_scalar(r, 384); t.count("  another share") }
            7 => { let z = if r.upto(1) == 0 { "secret" } else { "pq" }; s[z] = value(&rust::group(if z == "pq" { 256 } else { 384 }, 10, &vec![0; if z == "pq" { 32 } else { 48 }], &[]).unwrap()); t.count("  a share of zero") }
            _ => { let mut q = s["public"].take(); spoil(t, r, &mut q); s["public"] = q }
        }
    }
    let s = bytes(&s);
    t.same(i, "enroll_part", &blood::enroll_part(&s, &p, id, &seed), &rust::enroll_part(&s, &p, id, &seed));
}

fn finish_args(t: &mut Run, i: u64, r: &mut Rng, w: &World) {
    let a = r.upto(w.ids.len() as u64 - 1) as usize;
    let b = (a + 1) % w.ids.len();
    let pair = [w.ids[a], w.ids[b]];
    let mut id = 6 + r.upto(9) as u8;
    if w.ids.contains(&id) { return }
    let seed = r.bytes(32).try_into().unwrap();
    let mut p: Vec<Value> = [a, b].iter().map(|k| value(&rust::enroll_part(&w.shares[*k], &pair, id, &seed).unwrap())).collect();
    let mut q = value(&w.public);
    for _ in 0..1 + (r.upto(3) == 0) as u8 {
        let k = r.upto(1) as usize % p.len().max(1);
        match r.upto(10) {
            _ if p.is_empty() => {}
            0 => { id = an_id(r); t.count("  the new id") }
            1 => { p.pop(); t.count("  one part") }
            2 => { let x = p[k].clone(); p.push(x); t.count("  three parts") }
            3 => { let x = p[0].clone(); p[k] = x; t.count("  the same part twice") }
            4 => { p[k]["from"] = r.upto(16).into(); t.count("  a part from another") }
            5 => { p[k]["epoch"] = r.upto(5).into(); t.count("  a part of another epoch") }
            6 => { p[k]["x"] = a_scalar(r, 384); t.count("  another x") }
            7 => { p[k]["k"] = a_scalar(r, 256); t.count("  another k (not seen)") }
            8 => { let other = r.bytes(32).try_into().unwrap(); p[k] = value(&rust::enroll_part(&w.shares[[a, b][k]], &pair, id.clamp(6, 15), &other).unwrap_or_else(|_| bytes(&p[k]))); t.count("  masked by another seed") }
            9 => { p.reverse(); t.count("  in the other order") }
            _ => spoil(t, r, &mut q),
        }
    }
    let (q, p) = (bytes(&q), array(&p.iter().map(bytes).collect::<Vec<_>>()));
    t.same(i, "enroll_finish", &blood::enroll_finish(id, &q, &p), &rust::enroll_finish(id, &q, &p));
}

fn public_args(t: &mut Run, i: u64, r: &mut Rng, w: &World) {
    let mut q = value(&w.public);
    for _ in 0..r.upto(3) { spoil(t, r, &mut q) }
    let id = an_id(r);
    let q = bytes(&q);
    t.same(i, "with_cosigner", &blood::with_cosigner(&q, id), &rust::with_cosigner(&q, id));
    t.same(i, "without_cosigner", &blood::without_cosigner(&q, id), &rust::without_cosigner(&q, id));
    t.code(i, "next_id", blood::next_id(&q), rust::next_id(&q));
    t.code(i, "is_cosigner", blood::is_cosigner(id), rust::is_cosigner(id));
}

fn sealed_args(t: &mut Run, i: u64, r: &mut Rng, w: &World) {
    let part = serde_json::json!({"from": r.upto(255), "epoch": r.upto(u32::MAX as u64), "x": a_scalar(r, 384), "k": a_scalar(r, 256)});
    let mut key = w.key.clone();
    if r.upto(7) == 0 { let k = r.upto(32) as usize; key[k] ^= 1 << r.upto(7); t.count("  the key a bit off") }
    let mut random = stream(r, 256, 1, 4);
    if r.upto(7) == 0 { random.truncate(r.upto(40) as usize); t.count("  too few random bytes") }
    let p = bytes(&part);
    let (x, y) = (blood::seal_part(&p, &key, &random), rust::seal_part(&p, &key, &random));
    t.drawn(i, "seal_part", &x, &y);
    // Opened: as it is, damaged, by another key, or something else sealed to
    // the same key under the same label.
    let mut blob = match y.0 { Ok(b) => b, Err(_) => rust::seal_part(&p, &w.key, &r.bytes(256)).0.unwrap() };
    let mut ctx = w.ctx;
    match r.upto(8) {
        0 => { let k = r.upto(blob.len() as u64 - 1) as usize; blob[k] ^= 1 << r.upto(7); t.count("  a bit off") }
        1 => { blob.truncate(r.upto(blob.len() as u64) as usize); t.count("  cut short") }
        2 => { blob[0] = r.upto(8) as u8; t.count("  another tag on its point") }
        3 => { ctx = refusing(); t.count("  the device refuses") }
        4 => { ctx = lying(); t.count("  the device's answer is wrong") }
        5 | 6 => {
            // Its text odd, or no part at all.
            let text = if r.upto(3) == 0 { let n = r.upto(300) as usize; r.bytes(n) } else { mutate(r, &p) };
            let k = p256::PublicKey::from_sec1_bytes(&w.key).unwrap();
            blob = vulti_core::seal::seal(&k, &text, b"vulti/cosign-part/v1", &mut Fixed(r.u64())).unwrap();
            t.count("  another text sealed");
        }
        7 => { let k = p256::PublicKey::from_sec1_bytes(&w.key).unwrap(); blob = vulti_core::seal::seal(&k, &p, b"vulti/share/v1", &mut Fixed(r.u64())).unwrap(); t.count("  sealed under another label") }
        _ => {}
    }
    t.same(i, "open_part", &blood::open_part(ctx, &w.key, &blob), &rust::open_part(ctx, &w.key, &blob));
}
fn refusing() -> u64 { static K: std::sync::OnceLock<u64> = std::sync::OnceLock::new(); *K.get_or_init(|| host::add(host::Key::Refusing)) }
fn lying() -> u64 { static K: std::sync::OnceLock<u64> = std::sync::OnceLock::new(); *K.get_or_init(|| host::add(host::Key::Lying([7; 32]))) }

fn holds_args(t: &mut Run, i: u64, r: &mut Rng, w: &World) {
    let mut s = value(r.pick(&w.shares[..]));
    let n = r.upto(300) as usize;
    let mut context = r.bytes(n);
    let mut random = stream(r, 384, 1, 4);
    match r.upto(7) {
        0 => { s["id"] = r.upto(16).into(); t.count("  the share of another id") }
        1 => { s["secret"] = a_scalar(r, 384); t.count("  another share") }
        2 => { random.truncate(r.upto(100) as usize); t.count("  too few random bytes") }
        3 => { let mut q = s["public"].take(); spoil(t, r, &mut q); s["public"] = q }
        _ => {}
    }
    let s = bytes(&s);
    let (x, y) = (blood::prove_holds(&s, &context, &random), rust::prove_holds(&s, &context, &random));
    t.drawn(i, "prove_holds", &x, &y);
    let Ok(p) = y.0 else { return };
    let mut p = value(&p);
    let mut q = value(&w.public);
    match r.upto(8) {
        0 => { p["id"] = r.upto(16).into(); t.count("  a proof of another id") }
        1 => { p["epoch"] = r.upto(5).into(); t.count("  a proof of another epoch") }
        2 => { p["r"] = a_point(r); t.count("  another R") }
        3 => { p["r"] = negated(&p["r"]); t.count("  R negated") }
        4 => { p["s"] = a_scalar(r, 384); t.count("  another s") }
        5 => { context.push(0); t.count("  another context") }
        6 => spoil(t, r, &mut q),
        7 => {
            // The prover's id moved to the co-signers: no member.
            let id = p["id"].to_string();
            let x = q["verification_shares"].as_object_mut().unwrap().remove(&id);
            if let Some(x) = x { q["cosigners"] = serde_json::json!({ id: x }) }
            t.count("  only a co-signer of that id");
        }
        _ => {}
    }
    let (p, q) = (bytes(&p), bytes(&q));
    t.code(i, "verify_holds", blood::verify_holds(&q, &p, &context), rust::verify_holds(&q, &p, &context));
}

#[test]
fn json() {
    let mut t = Run::new("json", 200_000);
    split(&mut t);
    for i in t.all() {
        let mut r = t.rng(i);
        let what = r.upto(1) as i64;
        let epoch = if r.upto(3) == 0 { u32::MAX as u64 } else { r.upto(9) };
        let v = if what == 0 {
            serde_json::json!({"from": r.upto(255), "epoch": epoch, "x": a_scalar(&mut r, 384), "k": a_scalar(&mut r, 256)})
        } else {
            serde_json::json!({"id": r.upto(255), "epoch": epoch, "r": a_point(&mut r), "s": a_scalar(&mut r, 384)})
        };
        let text = bytes(&v);
        t.same(i, ["an EnrollPart", "a HoldsShare"][what as usize], &blood::json(what, &text), &rust::json(what, &text));
        let odd = if r.upto(5) == 0 {
            t.count("  as an array");
            let names: [&str; 4] = if what == 0 { ["from", "epoch", "x", "k"] } else { ["id", "epoch", "r", "s"] };
            let mut a: Vec<Value> = names.iter().map(|n| v[*n].clone()).collect();
            match r.upto(5) { 0 => { a.pop(); } 1 => a.push(0.into()), _ => {} }
            bytes(&a.into())
        } else { let mut m = mutate(&mut r, &text); if r.upto(3) == 0 { m = mutate(&mut r, &m) } m };
        t.same(i, "changed", &blood::json(what, &odd), &rust::json(what, &odd));
    }
    t.finish();
}

#[test]
fn every_id() {
    for id in 0..=255u8 { assert_eq!(blood::is_cosigner(id), rust::is_cosigner(id)) }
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

/// The pins "co-signer's parts" and "holds a share" of the core's
/// tests/hash_pins.rs, made by Blood.
#[test]
fn hash_pins() {
    let src = std::fs::read_to_string(concat!(env!("VULTI_CORE_DIR"), "/tests/hash_pins.rs")).unwrap();
    let want = |name: &str| src.split(&format!("\"{name}\",")).nth(1).unwrap().split('"').nth(1).unwrap().to_owned();
    let s = stream_of(2, 1 << 14);
    let mut at = 0;
    for c in [256, 384, 25519] { dealt(c, &s, &mut at); }
    // `vault(3)`'s shares, with `k` = 0x5eed + 3 dealt beside them.
    let mut at3 = 0;
    let (_, shares) = dealt(384, &stream_of(3, 1 << 12), &mut at3);
    let mut rng = Fixed(3);
    rand_core::TryRng::try_fill_bytes(&mut rng, &mut vec![0; at3]).unwrap();
    let ks = vulti_core::pq_share::deal(&p256::Scalar::from(0x5eed_u64 + 3), 2, &[1, 2, 3], &mut rng).unwrap();
    let shares: Vec<Vec<u8>> = shares.iter().zip(1u8..).map(|(s, id)| { let mut v = value(s); v["pq"] = serde_json::to_value(ks[&id]).unwrap(); bytes(&v) }).collect();
    let parts: Vec<Vec<u8>> = shares[..2].iter().map(|s| blood::enroll_part(s, &[1, 2], 6, &[5; 32]).unwrap()).collect();
    assert_eq!(pin(&array(&parts)), want("co-signer's parts"));
    // The partial unlock before it drew one scalar of 48 bytes.
    let held = blood::prove_holds(&shares[0], b"context", &s[at + 48..]).0.unwrap();
    assert_eq!(pin(&held), want("holds a share"));
}

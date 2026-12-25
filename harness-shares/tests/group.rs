//! blood/shares' group files against group.rs, function by function.
mod common;
use common::*;
use vsh_shares::*;

/// Ids for a list: sometimes 0, sometimes one twice, sometimes many.
fn some_ids(r: &mut Rng) -> Vec<u8> {
    let n = match r.upto(31) { 0 => 0, 1 => 200 + r.upto(55) as usize, _ => 1 + r.upto(7) as usize };
    let mut v = ids(r, n);
    if n > 0 {
        match r.upto(11) {
            0 => v[r.upto(n as u64 - 1) as usize] = 0,
            1 => { let x = *r.pick(&v); v.insert(r.upto(n as u64) as usize, x) }
            _ => {}
        }
    }
    v
}

#[test]
fn check_ids() {
    let mut t = Run::new("check-ids", 200_000);
    for i in t.all() {
        let mut r = t.rng(i);
        let v = some_ids(&mut r);
        t.code(i, "check_ids", blood::check_ids(&v), rust::check_ids(&v));
    }
    t.finish();
}

fn lagrange(c: i64) {
    let mut t = Run::new(&format!("lagrange-{c}"), 100_000);
    if t.first == 0 {
        for id in 0..=255u8 {
            t.same(id as u64, "id_scalar", &blood::group(c, 2, &[id], &[]), &rust::group(c, 2, &[id], &[]));
        }
        // Every pair of ids, both of the pair, at zero (and, for the ids a
        // vault has, at every other of them): every 2-of-n there is.
        let all = env("VSH_PERCENT", 100) == 100 && env("VSH_CASES", 0) == 0;
        for a in 1..=255u8 {
            for b in 1..=255u8 {
                if a == b || !(all || (a < 16 && b < 16)) { continue }
                t.same(0, "at zero, every pair", &blood::group(c, 3, &[a], &[a, b]), &rust::group(c, 3, &[a], &[a, b]));
                if a < 16 && b < 16 {
                    for at in 0..=16u8 {
                        t.same(0, "at an id, every pair", &blood::group(c, 4, &[a, at], &[a, b]), &rust::group(c, 4, &[a, at], &[a, b]));
                    }
                }
            }
        }
    }
    for i in t.all() {
        let mut r = t.rng(i);
        let v = some_ids(&mut r);
        let id = if v.is_empty() || r.upto(9) == 0 { r.upto(20) as u8 } else { *r.pick(&v) };
        if r.upto(1) == 0 {
            t.same(i, "at zero", &blood::group(c, 3, &[id], &v), &rust::group(c, 3, &[id], &v));
        } else {
            let at = match r.upto(9) { 0 => 0, 1 => id, _ => r.upto(255) as u8 };
            t.same(i, "at an id", &blood::group(c, 4, &[id, at], &v), &rust::group(c, 4, &[id, at], &v));
        }
    }
    t.finish();
}
#[test]
fn lagrange_p256() { lagrange(256) }
#[test]
fn lagrange_p384() { lagrange(384) }
#[test]
fn lagrange_ed() { lagrange(25519) }

fn hashes(c: i64) {
    let mut t = Run::new(&format!("hash-to-scalar-{c}"), 100_000);
    for i in t.all() {
        let mut r = t.rng(i);
        let some = |r: &mut Rng| { let n = match r.upto(7) { 0 => 0, 1 => r.upto(2000), _ => r.upto(130) }; r.bytes(n as usize) };
        let tag = if r.upto(3) == 0 { b"vulti/dkg-pok/v1".to_vec() } else { some(&mut r) };
        let mut parts = vec![];
        for _ in 0..r.upto(4) { let p = some(&mut r); parts.extend((p.len() as u32).to_le_bytes()); parts.extend(p); }
        t.same(i, "hash_to_scalar", &blood::group(c, 5, &tag, &parts), &rust::group(c, 5, &tag, &parts));
    }
    t.finish();
}
#[test]
fn hashes_p256() { hashes(256) }
#[test]
fn hashes_p384() { hashes(384) }
#[test]
fn hashes_ed() { hashes(25519) }

/// The eight points of small order of Ed25519, as they encode.
fn small() -> Vec<Vec<u8>> {
    curve25519_dalek::constants::EIGHT_TORSION.iter().map(|p| p.compress().to_bytes().to_vec()).collect()
}

/// An encoding of a point: valid, or wrong in one way.
fn an_encoding(r: &mut Rng, c: i64, t: &mut Run) -> Vec<u8> {
    let p = rust::group(c, 6, &in_range(r, c), &[]).unwrap();
    let k = r.upto(11);
    if c == 25519 && (2..=4).contains(&k) {
        t.count("  small order, or with such a part");
        use curve25519_dalek::edwards::CompressedEdwardsY as Y;
        let s = Y(r.pick(&small()).clone().try_into().unwrap()).decompress().unwrap();
        return if k == 2 { s } else { Y(p.try_into().unwrap()).decompress().unwrap() + s }.compress().to_bytes().to_vec();
    }
    if c == 25519 && k == 5 {
        t.count("  y not below p, or sign of zero");
        // p + small, with and without the sign.
        let mut v = vec![0xff; 32];
        v[0] = 0xec + r.upto(19) as u8;
        v[31] = 0x7f | (r.upto(1) as u8) << 7;
        if r.upto(3) == 0 { v = vec![0; 32]; v[0] = r.upto(5) as u8; v[31] = (r.upto(1) as u8) << 7; }
        return v;
    }
    match k {
        0 | 1 => { t.count("  as it is"); p }
        2 if c != 25519 => { t.count("  uncompressed"); long(c, &p) }
        3 => { t.count("  the identity"); vec![0] }
        4 => { t.count("  another tag"); let mut p = if r.upto(1) == 0 { p } else { long(c, &p) }; p[0] = r.upto(8) as u8; p }
        5 => { t.count("  uncompressed, a bit off"); let mut p = long(c, &p); let n = p.len() as u64; p[1 + r.upto(n - 2) as usize] ^= 1 << r.upto(7); p }
        6 => { t.count("  a bit off"); let mut p = p; let n = p.len() as u64; p[r.upto(n - 1) as usize] ^= 1 << r.upto(7); p }
        7 => { t.count("  random bytes"); let n = p.len(); let mut v = r.bytes(n); if c != 25519 { v[0] = 2 + (v[0] & 1) } v }
        8 => { t.count("  cut short"); p[..r.upto(p.len() as u64 - 1) as usize].to_vec() }
        9 => { t.count("  longer"); let mut p = p; let n = 1 + r.upto(40) as usize; p.extend(r.bytes(n)); p }
        10 => { t.count("  all ones"); vec![0xff; p.len()] }
        _ => { t.count("  as it is"); p }
    }
}
/// A point of a NIST curve uncompressed, by way of its JSON.
fn long(c: i64, p: &[u8]) -> Vec<u8> {
    let j = rust::group(c, 8, p, &[]).unwrap();
    let h = std::str::from_utf8(&j[1..j.len() - 1]).unwrap();
    unhex(&h[h.len() - 2 * (1 + 2 * len(c))..])
}

fn points(c: i64) {
    let mut t = Run::new(&format!("points-{c}"), 100_000);
    for i in t.all() {
        let mut r = t.rng(i);
        let e = an_encoding(&mut r, c, &mut t);
        t.same(i, "a point decoded and encoded", &blood::group(c, 1, &e, &[]), &rust::group(c, 1, &e, &[]));
        if r.upto(3) == 0 {
            let k = number(&mut r, c);
            t.same(i, "public(k G)", &blood::group(c, 6, &k, &[]), &rust::group(c, 6, &k, &[]));
            t.same(i, "a scalar", &blood::group(c, 7, &k, &[]), &rust::group(c, 7, &k, &[]));
        }
    }
    t.finish();
}
#[test]
fn points_p256() { points(256) }
#[test]
fn points_p384() { points(384) }
#[test]
fn points_ed() { points(25519) }

fn json(c: i64) {
    let mut t = Run::new(&format!("json-values-{c}"), 100_000);
    for i in t.all() {
        let mut r = t.rng(i);
        // A point.
        let p = rust::group(c, 6, &in_range(&mut r, c), &[]).unwrap();
        let j = rust::group(c, 8, &p, &[]);
        t.same(i, "a point written", &blood::group(c, 8, &p, &[]), &j);
        let j = j.unwrap();
        let odd = if c != 25519 && r.upto(3) == 0 {
            // Its DER around other bytes: a point in another form, of another
            // length, the lengths right or not.
            t.count("  another point in the DER");
            let e = an_encoding(&mut r, c, &mut t);
            let mut d = unhex(std::str::from_utf8(&j[1..j.len() - 1]).unwrap());
            let head = d.len() - (1 + 2 * len(c));
            d.truncate(head);
            if r.upto(3) != 0 { d[1] = (head - 2 + e.len()) as u8; d[head - 2] = (1 + e.len()) as u8; }
            if r.upto(15) == 0 { let k = r.upto(head as u64 - 1) as usize; d[k] ^= 1 << r.upto(7); }
            d.extend(e);
            format!("\"{}\"", hex::encode(d)).into_bytes()
        } else if c == 25519 && r.upto(2) == 0 {
            format!("\"{}\"", hex::encode(an_encoding(&mut r, c, &mut t))).into_bytes()
        } else if r.upto(7) == 0 { j } else { mutate(&mut r, &j) };
        t.same(i, "a point read", &blood::group(c, 9, &odd, &[]), &rust::group(c, 9, &odd, &[]));
        // A scalar.
        let k = number(&mut r, c);
        let j = rust::group(c, 10, &k, &[]);
        t.same(i, "a scalar written", &blood::group(c, 10, &k, &[]), &j);
        let odd = match j {
            // Not below the order, or of another length.
            Err(_) if c == 25519 => serde_json::to_vec(&k).unwrap(),
            Err(_) => format!("\"{}\"", hex::encode(&k)).into_bytes(),
            Ok(_) if r.upto(5) == 0 => {
                t.count("  a scalar of another length");
                let n = r.upto(2 * k.len() as u64) as usize;
                let mut b = r.bytes(n);
                b.iter_mut().for_each(|b| *b &= 0x0f);
                if c == 25519 { serde_json::to_vec(&b).unwrap() } else { let h = hex::encode(b); format!("\"{}\"", &h[(r.upto(7) == 0 && !h.is_empty()) as usize..]).into_bytes() }
            }
            Ok(j) if r.upto(7) == 0 => j,
            Ok(j) => mutate(&mut r, &j),
        };
        t.same(i, "a scalar read", &blood::group(c, 11, &odd, &[]), &rust::group(c, 11, &odd, &[]));
    }
    t.finish();
}
#[test]
fn json_p256() { json(256) }
#[test]
fn json_p384() { json(384) }
#[test]
fn json_ed() { json(25519) }

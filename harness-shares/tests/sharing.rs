//! blood/shares' sharing files against sharing.rs: whole key generations and
//! reshares, the devices partly Blood's and partly Rust's, and the same with
//! something wrong.
//!
//! The counts of VSH_SPLIT's parts add up: `VSH_SPLIT=k/n` runs the k-th of n
//! slices of the cases (k from 0), to use the cores.
mod common;
use common::*;
use vsh_shares::*;

/// What one device made and what each side said it was.
struct Dealt {
    dealer: u8,
    /// Per id of `to`: a byte, the scalar.
    shares: Vec<Vec<u8>>,
    /// The dealing's JSON.
    json: Vec<u8>,
}

fn cut(c: i64, dealer: u8, to: &[u8], o: Vec<u8>) -> Dealt {
    let one = 1 + len(c);
    Dealt {
        dealer,
        shares: (0..to.len()).map(|k| o[one * k + 1..one * (k + 1)].to_vec()).collect(),
        json: o[one * to.len()..].to_vec(),
    }
}

fn array(all: &[Vec<u8>]) -> Vec<u8> {
    let mut o = vec![b'['];
    o.extend(all.join(&b','));
    o.push(b']');
    o
}

/// The records of the shares `k` devices dealt to the `at`-th id of `to`.
fn mine(d: &[Dealt], at: usize) -> Vec<u8> {
    d.iter().flat_map(|d| [&[d.dealer][..], &d.shares[at]].concat()).collect()
}

/// `public` of a key share's JSON.
fn public_of(share: &[u8]) -> Vec<u8> {
    // As it is written: the rest of the object between "public": and its end.
    let v: serde_json::Value = serde_json::from_slice(share).unwrap();
    let text = serde_json::to_vec(&v["public"]).unwrap();
    text
}

struct World {
    c: i64,
    threshold: u8,
    members: Vec<u8>,
    dealers: Vec<u8>,
    context: Vec<u8>,
    dealt: Vec<Dealt>,
}

impl World {
    fn new(r: &mut Rng, c: i64, small: bool) -> World {
        // Mostly what the app has: two of two to five.
        let n = if small || r.upto(3) != 0 { 2 + r.upto(1) } else { 2 + r.upto(3) } as usize;
        let threshold = if r.upto(7) == 0 { 2 + r.upto(n as u64 - 2) as u8 } else { 2 };
        let members = if r.upto(1) == 0 { (1..=n as u8).collect() } else { ids(r, n) };
        let dealers = if r.upto(3) == 0 { members[..(threshold as u64 + r.upto(n as u64 - threshold as u64)) as usize].to_vec() } else { members.clone() };
        let k = r.upto(40) as usize;
        let context = r.bytes(k);
        World { c, threshold, members, dealers, context, dealt: vec![] }
    }

    /// Each dealer deals, by both sides from the same bytes; the two must be
    /// the same. Then one of the two is taken.
    fn deal(&mut self, t: &mut Run, i: u64, r: &mut Rng) {
        for &d in &self.dealers {
            let s = stream(r, self.c, self.threshold as usize + 1, 400);
            let b = blood::dkg_deal(self.c, d, self.threshold, &self.context, &s, &self.members);
            let k = rust::dkg_deal(self.c, d, self.threshold, &self.context, &s, &self.members);
            t.drawn(i, "dkg_deal", &b, &k);
            match if r.upto(1) == 0 { b.0 } else { k.0 } {
                Ok(o) => self.dealt.push(cut(self.c, d, &self.members, o)),
                // A zero was drawn: BadPoint. That device deals again.
                Err(_) => {
                    let s = r.bytes(64 * (self.threshold as usize + 2));
                    let o = rust::dkg_deal(self.c, d, self.threshold, &self.context, &s, &self.members).0.unwrap();
                    self.dealt.push(cut(self.c, d, &self.members, o));
                }
            }
        }
    }

    fn json(&self) -> Vec<u8> { array(&self.dealt.iter().map(|d| d.json.clone()).collect::<Vec<_>>()) }

    /// Finalizes for the `at`-th member on both sides.
    fn finalize(&self, t: &mut Run, i: u64, at: usize) -> Option<Vec<u8>> {
        let d = if self.dealers == self.members { None } else { Some(&self.dealers[..]) };
        let (j, s) = (self.json(), mine(&self.dealt, at));
        let what = if d.is_none() { "dkg_finalize" } else { "dkg_finalize_from" };
        let b = blood::dkg_finalize(self.c, self.members[at], self.threshold, d, &self.members, &self.context, &j, &s);
        let k = rust::dkg_finalize(self.c, self.members[at], self.threshold, d, &self.members, &self.context, &j, &s);
        t.same(i, what, &b, &k);
        if at % 2 == 0 { b.ok() } else { k.ok() }
    }
}

fn split(t: &mut Run) {
    if let Ok(s) = std::env::var("VSH_SPLIT") {
        let (k, n) = s.split_once('/').unwrap();
        let (k, n): (u64, u64) = (k.parse().unwrap(), n.parse().unwrap());
        let from = t.cases * k / n;
        let to = t.cases * (k + 1) / n;
        t.first += from;
        t.cases = to - from;
    }
}

/// `sum of λ_i s_i` over a set, in the exponent of nothing: what the shares of
/// `ids` make at zero, by the core's own coefficients.
fn at_zero(c: i64, ids: &[u8], shares: &[&[u8]]) -> Vec<u8> {
    use p256::elliptic_curve::ff::PrimeField;
    fn of<S: PrimeField>(c: i64, ids: &[u8], shares: &[&[u8]]) -> Vec<u8> {
        let get = |b: &[u8]| { let mut r = S::Repr::default(); r.as_mut().copy_from_slice(b); S::from_repr(r).unwrap() };
        let mut k = S::ZERO;
        for (id, s) in ids.iter().zip(shares) { k += get(&rust::group(c, 3, &[*id], ids).unwrap()) * get(s); }
        k.to_repr().as_ref().to_vec()
    }
    match c { 256 => of::<p256::Scalar>(c, ids, shares), 384 => of::<p384::Scalar>(c, ids, shares), _ => of::<curve25519_dalek::Scalar>(c, ids, shares) }
}

/// The secret scalar in a key share's JSON.
fn secret(c: i64, share: &[u8]) -> Vec<u8> {
    let v: serde_json::Value = serde_json::from_slice(share).unwrap();
    rust::group(c, 11, &serde_json::to_vec(&v["secret"]).unwrap(), &[]).unwrap()
}

/// Key generations, whole: every device deals, every device finalizes, any
/// `threshold` of them make the secret of the group key.
fn dkg(c: i64) {
    // 2.6 dealings a case or so; the report has the count.
    let mut t = Run::new(&format!("dkg-{c}"), 21_000);
    split(&mut t);
    for i in t.all() {
        let mut r = t.rng(i);
        let mut w = World::new(&mut r, c, false);
        w.deal(&mut t, i, &mut r);
        // One device of each case; one case in eight, all of them.
        if r.upto(7) != 0 {
            let at = r.upto(w.members.len() as u64 - 1) as usize;
            w.finalize(&mut t, i, at);
            continue;
        }
        let shares: Vec<Vec<u8>> = (0..w.members.len()).filter_map(|at| w.finalize(&mut t, i, at)).collect();
        if shares.len() != w.members.len() { continue }
        let public = public_of(&shares[0]);
        assert!(shares.iter().all(|s| public_of(s) == public), "case {i}: the devices' public shares differ");
        t.count("every device: the same public shares");
        let group: serde_json::Value = serde_json::from_slice(&public).unwrap();
        // Every pair, when two are enough.
        if w.threshold == 2 {
            for a in 0..shares.len() {
                for b in 0..shares.len() {
                    if a == b { continue }
                    let k = at_zero(c, &[w.members[a], w.members[b]], &[&secret(c, &shares[a]), &secret(c, &shares[b])]);
                    let p = rust::group(c, 8, &rust::group(c, 6, &k, &[]).unwrap(), &[]).unwrap();
                    assert_eq!(serde_json::from_slice::<serde_json::Value>(&p).unwrap(), group["group_public"], "case {i}: a pair makes another key");
                    t.count("every pair: the group's key");
                }
            }
        }
    }
    t.finish();
}
#[test]
fn dkg_p256() { dkg(256) }
#[test]
fn dkg_p384() { dkg(384) }
#[test]
fn dkg_ed() { dkg(25519) }

/// Reshares: a sharing is made once a world by the core, then reshared with
/// each member absent in turn, to a new set.
fn reshare(c: i64) {
    let mut t = Run::new(&format!("reshare-{c}"), 50_000);
    split(&mut t);
    // Eight reshares of each world: its making is not what is tested here.
    let mut world: Option<(u64, World, Vec<Vec<u8>>)> = None;
    for i in t.all() {
        let id = i / 8;
        if world.as_ref().map(|w| w.0) != Some(id) {
            let mut r = t.rng(u64::MAX - id);
            let mut w = World::new(&mut r, c, false);
            w.dealers = w.members.clone();
            for &d in &w.dealers {
                let s = r.bytes(64 * (w.threshold as usize + 2));
                let o = rust::dkg_deal(c, d, w.threshold, &w.context, &s, &w.members).0.unwrap();
                w.dealt.push(cut(c, d, &w.members, o));
            }
            let j = w.json();
            let shares = (0..w.members.len()).map(|at| rust::dkg_finalize(c, w.members[at], w.threshold, None, &w.members, &w.context, &j, &mine(&w.dealt, at)).unwrap()).collect();
            world = Some((id, w, shares));
        }
        let (_, w, shares) = world.as_ref().unwrap();
        let mut r = t.rng(i);
        let n = w.members.len();
        // The member of this turn is absent, if enough stay; and of the rest
        // sometimes only as many as are needed take part.
        let mut there: Vec<usize> = (0..n).collect();
        if n > w.threshold as usize { there.remove(i as usize % n); t.count("one member absent"); } else { t.count("every member needed") }
        if r.upto(1) == 0 { there.truncate(w.threshold as usize) }
        if r.upto(1) == 0 { there.reverse() }
        let participants: Vec<u8> = there.iter().map(|k| w.members[*k]).collect();
        let m = 2 + r.upto(2) as usize;
        let members = if r.upto(1) == 0 { w.members.clone() } else { ids(&mut r, m) };
        let threshold = if r.upto(7) == 0 { 2 + r.upto(members.len() as u64 - 2) as u8 } else { 2 };
        let mut dealt = vec![];
        for &k in &there {
            let s = r.bytes(64 * (threshold as usize + 1));
            let b = blood::reshare_deal(c, &shares[k], &participants, threshold, &s, &members);
            let q = rust::reshare_deal(c, &shares[k], &participants, threshold, &s, &members);
            t.drawn(i, "reshare_deal", &b, &q);
            dealt.push(cut(c, w.members[k], &members, if r.upto(1) == 0 { b.0 } else { q.0 }.unwrap()));
        }
        let j = array(&dealt.iter().map(|d| d.json.clone()).collect::<Vec<_>>());
        let old = public_of(&shares[0]);
        let at = r.upto(members.len() as u64 - 1) as usize;
        let s = mine(&dealt, at);
        let b = blood::reshare_finalize(c, members[at], &old, &participants, threshold, &members, &j, &s);
        let q = rust::reshare_finalize(c, members[at], &old, &participants, threshold, &members, &j, &s);
        t.same(i, "reshare_finalize", &b, &q);
        if let Ok(new) = &q {
            let p: serde_json::Value = serde_json::from_slice(new).unwrap();
            let o: serde_json::Value = serde_json::from_slice(&old).unwrap();
            assert_eq!(p["public"]["group_public"], o["group_public"]);
            t.count("the group's key stayed");
            // What a new id's share must be.
            if r.upto(7) == 0 {
                let id = r.upto(255) as u8;
                let q = public_of(new);
                t.same(i, "verification_share_at", &blood::share_at(c, 1, &q, id), &rust::share_at(c, 1, &q, id));
            }
        }
    }
    t.finish();
}
#[test]
fn reshare_p256() { reshare(256) }
#[test]
fn reshare_p384() { reshare(384) }
#[test]
fn reshare_ed() { reshare(25519) }

/// The order of the checks: every argument of every step wrong in turn, or
/// two at once. The same error, of the same device.
fn tampered(c: i64) {
    let mut t = Run::new(&format!("tampered-{c}"), 100_000);
    split(&mut t);
    let mut world: Option<(u64, World, Vec<Vec<u8>>)> = None;
    for i in t.all() {
        let id = i / 40;
        if world.as_ref().map(|w| w.0) != Some(id) {
            let mut r = t.rng(u64::MAX - id);
            let mut w = World::new(&mut r, c, false);
            w.dealers = w.members.clone();
            for &d in &w.dealers {
                let s = r.bytes(64 * (w.threshold as usize + 2));
                let o = rust::dkg_deal(c, d, w.threshold, &w.context, &s, &w.members).0.unwrap();
                w.dealt.push(cut(c, d, &w.members, o));
            }
            let j = w.json();
            let shares = (0..w.members.len()).map(|at| rust::dkg_finalize(c, w.members[at], w.threshold, None, &w.members, &w.context, &j, &mine(&w.dealt, at)).unwrap()).collect();
            world = Some((id, w, shares));
        }
        let (_, w, shares) = world.as_ref().unwrap();
        let mut r = t.rng(i);
        match r.upto(9) {
            0 => deal_args(&mut t, i, &mut r, w),
            1 => reshare_deal_args(&mut t, i, &mut r, w, shares),
            2 => share_at_args(&mut t, i, &mut r, w, shares),
            3..=6 => dkg_args(&mut t, i, &mut r, w),
            _ => reshare_args(&mut t, i, &mut r, w, shares),
        }
    }
    t.finish();
}
#[test]
fn tampered_p256() { tampered(256) }
#[test]
fn tampered_p384() { tampered(384) }
#[test]
fn tampered_ed() { tampered(25519) }

fn bad_ids(r: &mut Rng, v: &mut Vec<u8>) {
    match r.upto(6) {
        0 => { v.pop(); }
        1 => { let k = r.upto(v.len() as u64) as usize; v.insert(k, 0) }
        2 if !v.is_empty() => { let x = *r.pick(v); v.push(x) }
        3 => { let x = 1 + r.upto(254) as u8; v.push(x) }
        4 if !v.is_empty() => { let k = r.upto(v.len() as u64 - 1) as usize; v[k] = 1 + r.upto(254) as u8 }
        5 => v.clear(),
        _ => v.reverse(),
    }
}

fn deal_args(t: &mut Run, i: u64, r: &mut Rng, w: &World) {
    let d = if r.upto(2) == 0 { 0 } else { r.upto(255) as u8 };
    let threshold = match r.upto(3) { 0 => r.upto(2) as u8, 1 => 5 + r.upto(6) as u8, _ => 2 };
    let mut s = stream(r, w.c, threshold.max(2) as usize + 1, 2);
    if r.upto(5) == 0 { s.truncate(r.upto(s.len() as u64) as usize) }
    let to = [0, 1, 2, 255, r.upto(255) as u8];
    t.drawn(i, "dkg_deal", &blood::dkg_deal(w.c, d, threshold, &w.context, &s, &to), &rust::dkg_deal(w.c, d, threshold, &w.context, &s, &to));
}

fn reshare_deal_args(t: &mut Run, i: u64, r: &mut Rng, w: &World, shares: &[Vec<u8>]) {
    let mut p = w.members.clone();
    if r.upto(3) != 0 { bad_ids(r, &mut p) }
    let threshold = match r.upto(3) { 0 => r.upto(2) as u8, _ => 2 };
    let mut s = stream(r, w.c, threshold.max(2) as usize, 2);
    if r.upto(5) == 0 { s.truncate(r.upto(s.len() as u64) as usize) }
    let mut k = r.pick(shares).clone();
    if r.upto(3) == 0 { k = replace_number(r, &k, "\"id\":") }
    if r.upto(7) == 0 { k = replace_number(r, &k, "\"threshold\":") }
    t.drawn(i, "reshare_deal", &blood::reshare_deal(w.c, &k, &p, threshold, &s, &w.members), &rust::reshare_deal(w.c, &k, &p, threshold, &s, &w.members));
}

/// The number after `name` as another one.
fn replace_number(r: &mut Rng, text: &[u8], name: &str) -> Vec<u8> {
    let s = std::str::from_utf8(text).unwrap();
    let from = s.find(name).unwrap() + name.len();
    let to = from + s[from..].find(|c: char| !c.is_ascii_digit()).unwrap();
    let n = match r.upto(3) { 0 => 0, 1 => 255, _ => r.upto(6) };
    format!("{}{n}{}", &s[..from], &s[to..]).into_bytes()
}

fn share_at_args(t: &mut Run, i: u64, r: &mut Rng, w: &World, shares: &[Vec<u8>]) {
    let mut q = public_of(&shares[0]);
    if r.upto(2) == 0 { q = replace_number(r, &q, "\"threshold\":") }
    // Co-signers: points of their own; one may have a member's id.
    if r.upto(1) == 0 {
        q.pop();
        let mut m = vec![];
        for id in ids(r, 2) {
            let p = rust::group(w.c, 8, &rust::group(w.c, 6, &in_range(r, w.c), &[]).unwrap(), &[]).unwrap();
            m.push([format!("\"{id}\":").as_bytes(), &p[..]].concat());
        }
        q.extend(b",\"cosigners\":{");
        q.extend(m.join(&b','));
        q.extend(b"}}");
    }
    let id = match r.upto(3) { 0 => 0, 1 => *r.pick(&w.members), _ => r.upto(20) as u8 };
    for (op, what) in [(0, "verification_share"), (1, "verification_share_at")] {
        t.same(i, what, &blood::share_at(w.c, op, &q, id), &rust::share_at(w.c, op, &q, id));
    }
}

/// Dealings and shares with something wrong. The points and scalars stay
/// valid ones: what is not is refused by the JSON, tested elsewhere.
fn spoil(r: &mut Rng, c: i64, all: &mut Vec<Vec<u8>>, mine: &mut Vec<Vec<u8>>, t: &mut Run) {
    use serde_json::Value;
    let k = r.upto(all.len() as u64 - 1) as usize;
    let other = r.upto(all.len() as u64 - 1) as usize;
    let mut v: Value = serde_json::from_slice(&all[k]).unwrap();
    let point = |r: &mut Rng| -> Value { serde_json::from_slice(&rust::group(c, 8, &rust::group(c, 6, &in_range(r, c), &[]).unwrap(), &[]).unwrap()).unwrap() };
    let n = v["commitments"].as_array().unwrap().len() as u64;
    let what = match r.upto(17) {
        0 if n > 0 => { let p = point(r); let x = r.upto(n - 1) as usize; v["commitments"][x] = p; "a commitment another point" }
        1 => { v["commitments"].as_array_mut().unwrap().pop(); "a commitment short" }
        2 => { let p = point(r); v["commitments"].as_array_mut().unwrap().push(p); "a commitment more" }
        3 => { v["commitments"] = Value::Array(vec![]); "no commitments" }
        4 if n > 1 => { v["commitments"].as_array_mut().unwrap().swap(0, 1); "commitments swapped" }
        5 => { v["proof"] = if v["proof"].is_null() { serde_json::json!({"r": point(r), "s": scalar_json(r, c)}) } else { Value::Null }; "the proof there or not" }
        6 if !v["proof"].is_null() => { v["proof"]["r"] = point(r); "R of the proof another" }
        7 if !v["proof"].is_null() => { v["proof"]["s"] = scalar_json(r, c); "s of the proof another" }
        8 => { let d: Value = (match r.upto(2) { 0 => 0, 1 => r.upto(255), _ => { let o: Value = serde_json::from_slice(&all[other]).unwrap(); o["dealer"].as_u64().unwrap() } }).into(); v["dealer"] = d; "from another dealer" }
        9 => { let o = all[other].clone(); all.push(o); "a dealing twice" }
        10 => { all.remove(k); mine.reverse(); "a dealing gone"  }
        11 if !mine.is_empty() => { let p = r.pick(mine)[0]; mine.retain(|m| m[0] != p); "a share gone" }
        12 | 13 if !mine.is_empty() => { let j = r.upto(mine.len() as u64 - 1) as usize; let s = in_range(r, c); mine[j][1..].copy_from_slice(&s); "a share another number" }
        14 if !mine.is_empty() => { let j = r.upto(mine.len() as u64 - 1) as usize; mine[j][1..].fill(0); "a share zero" }
        15 if mine.len() > 1 => { let a = mine[0][1..].to_vec(); let b = mine[1][1..].to_vec(); mine[0][1..].copy_from_slice(&b); mine[1][1..].copy_from_slice(&a); "two shares swapped" }
        16 => {
            // The negatives of all commitments: only a sign apart.
            for p in v["commitments"].as_array_mut().unwrap() { *p = negated(c, p) }
            "every commitment negated"
        }
        _ => { let j = r.upto(all.len() as u64 - 1) as usize; all.swap(k, j); "dealings in another order" }
    };
    t.count(&format!("  {what}"));
    if !what.starts_with("a dealing") && what != "dealings in another order" { all[k] = serde_json::to_vec(&v).unwrap() }
}

fn scalar_json(r: &mut Rng, c: i64) -> serde_json::Value {
    serde_json::from_slice(&rust::group(c, 10, &in_range(r, c), &[]).unwrap()).unwrap()
}

fn negated(c: i64, p: &serde_json::Value) -> serde_json::Value {
    let mut b = rust::group(c, 9, &serde_json::to_vec(p).unwrap(), &[]).unwrap();
    if c == 25519 { b[31] ^= 0x80 } else { b[0] ^= 1 }
    serde_json::from_slice(&rust::group(c, 8, &b, &[]).unwrap()).unwrap()
}

fn dkg_args(t: &mut Run, i: u64, r: &mut Rng, w: &World) {
    let mut all: Vec<Vec<u8>> = w.dealt.iter().map(|d| d.json.clone()).collect();
    let at = r.upto(w.members.len() as u64 - 1) as usize;
    let mut m: Vec<Vec<u8>> = w.dealt.iter().map(|d| [&[d.dealer][..], &d.shares[at]].concat()).collect();
    let (mut me, mut threshold, mut dealers, mut members, mut x) = (w.members[at], w.threshold, w.members.clone(), w.members.clone(), w.context.clone());
    for _ in 0..1 + (r.upto(3) == 0) as u8 {
        match r.upto(9) {
            0 => { me = r.upto(255) as u8; t.count("  me") }
            1 => { threshold = r.upto(4) as u8; t.count("  the threshold") }
            2 => { bad_ids(r, &mut dealers); t.count("  the dealers") }
            3 => { bad_ids(r, &mut members); t.count("  the members") }
            4 => { x.push(0); t.count("  the context") }
            _ => if !all.is_empty() { spoil(r, w.c, &mut all, &mut m, t) },
        }
    }
    let (j, s) = (array(&all), m.concat());
    // With the dealers as they are, either function.
    let d = if dealers == members && r.upto(1) == 0 { None } else { Some(&dealers[..]) };
    t.same(i, "dkg_finalize(_from)", &blood::dkg_finalize(w.c, me, threshold, d, &members, &x, &j, &s), &rust::dkg_finalize(w.c, me, threshold, d, &members, &x, &j, &s));
}

fn reshare_args(t: &mut Run, i: u64, r: &mut Rng, w: &World, shares: &[Vec<u8>]) {
    let mut p = w.members[..w.threshold as usize].to_vec();
    let mut members = w.members.clone();
    let at = r.upto(members.len() as u64 - 1) as usize;
    let (mut all, mut m) = (vec![], vec![]);
    for k in 0..p.len() {
        let s = r.bytes(64 * 3);
        let d = cut(w.c, p[k], &members, rust::reshare_deal(w.c, &shares[k], &p, 2, &s, &members).0.unwrap());
        all.push(d.json);
        m.push([&[d.dealer][..], &d.shares[at]].concat());
    }
    let mut old: serde_json::Value = serde_json::from_slice(&public_of(&shares[0])).unwrap();
    let (mut me, mut threshold) = (members[at], 2);
    for _ in 0..1 + (r.upto(3) == 0) as u8 {
        match r.upto(13) {
            0 => { me = r.upto(255) as u8; t.count("  me") }
            1 => { threshold = r.upto(4) as u8; t.count("  the threshold") }
            2 => { bad_ids(r, &mut p); t.count("  the participants") }
            3 => { bad_ids(r, &mut members); t.count("  the members") }
            4 => { old["epoch"] = (*r.pick(&[u32::MAX, u32::MAX - 1, 7])).into(); t.count("  the old epoch") }
            5 => { old["threshold"] = r.upto(5).into(); t.count("  the old threshold") }
            6 => { old["group_public"] = negated(w.c, &old["group_public"]); t.count("  the group's key negated") }
            7 => { let id = r.pick(&w.members).to_string(); old["verification_shares"].as_object_mut().unwrap().remove(&id); t.count("  an old verification share gone") }
            8 => { let id = r.pick(&w.members).to_string(); if !old["verification_shares"][&id].is_null() { old["verification_shares"][&id] = negated(w.c, &old["verification_shares"][&id]); } t.count("  an old verification share negated") }
            _ => if !all.is_empty() { spoil(r, w.c, &mut all, &mut m, t) },
        }
    }
    let (q, j, s) = (serde_json::to_vec(&old).unwrap(), array(&all), m.concat());
    t.same(i, "reshare_finalize", &blood::reshare_finalize(w.c, me, &q, &p, threshold, &members, &j, &s), &rust::reshare_finalize(w.c, me, &q, &p, threshold, &members, &j, &s));
}

/// A key share as it can be: with a sealed key, `k_j`, a share of the root
/// (which can hold all of that itself), co-signers.
fn whole_share(r: &mut Rng, c: i64, depth: u32) -> Vec<u8> {
    use serde_json::{json, Value};
    let point = |r: &mut Rng| -> Value { serde_json::from_slice(&rust::group(c, 8, &rust::group(c, 6, &in_range(r, c), &[]).unwrap(), &[]).unwrap()).unwrap() };
    let map = |r: &mut Rng, n: usize| -> Value { Value::Object(ids(r, n).iter().map(|i| (i.to_string(), point(r))).collect()) };
    let mut v = json!({
        "id": r.upto(255), "secret": scalar_json(r, c),
        "public": {"epoch": if r.upto(3) == 0 { u32::MAX as u64 } else { r.upto(9) }, "threshold": r.upto(255), "group_public": point(r), "verification_shares": Value::Null},
    });
    let n = r.upto(3) as usize;
    v["public"]["verification_shares"] = map(r, n);
    if r.upto(2) == 0 { let n = r.upto(2) as usize; v["public"]["cosigners"] = map(r, n) }
    if r.upto(2) == 0 { let n = r.upto(60) as usize; v["sealed_key"] = r.bytes(n).into() }
    if r.upto(1) == 0 { v["pq"] = scalar_json(r, 256) }
    if r.upto(7) == 0 { v["pq"] = Value::Null }
    if depth > 0 && r.upto(1) == 0 { v["sign"] = serde_json::from_slice(&whole_share(r, 25519, depth - 1)).unwrap() }
    serde_json::to_vec(&v).unwrap()
}

/// The same object as the array of its values, serde's other form of a
/// struct: `depth` levels of it, at chance.
fn as_array(r: &mut Rng, v: &serde_json::Value, names: &[&str]) -> serde_json::Value {
    let mut a: Vec<serde_json::Value> = names.iter().map(|n| v[*n].clone()).collect();
    while r.upto(1) == 0 && !a.is_empty() { a.pop(); }
    if r.upto(9) == 0 { a.push(0.into()) }
    a.into()
}

fn json(c: i64) {
    let mut t = Run::new(&format!("json-{c}"), 100_000);
    split(&mut t);
    for i in t.all() {
        let mut r = t.rng(i);
        let what = r.upto(3) as i64;
        let text = match what {
            3 => { let d = r.upto(3) as u32; whole_share(&mut r, c, d) }
            2 => public_of(&whole_share(&mut r, c, 0)),
            _ => {
                let one = |r: &mut Rng| {
                    let s = r.bytes(64 * 5);
                    let n = 2 + r.upto(1) as u8;
                    let d = cut(c, 1, &[], rust::dkg_deal(c, 1 + r.upto(254) as u8, n, b"", &s, &[]).0.unwrap()).json;
                    if r.upto(2) != 0 { return d }
                    let mut v: serde_json::Value = serde_json::from_slice(&d).unwrap();
                    if r.upto(1) == 0 { v["proof"] = serde_json::Value::Null } else { v.as_object_mut().unwrap().remove("proof"); }
                    serde_json::to_vec(&v).unwrap()
                };
                if what == 0 { one(&mut r) } else { let n = r.upto(2); array(&(0..n).map(|_| one(&mut r)).collect::<Vec<_>>()) }
            }
        };
        let names = ["a Dealing", "dealings", "PublicShares", "a KeyShare"];
        t.same(i, names[what as usize], &blood::json(c, what, &text), &rust::json(c, what, &text));
        // Serde's array form.
        let odd = if what != 1 && r.upto(5) == 0 {
            t.count("  as an array");
            let v: serde_json::Value = serde_json::from_slice(&text).unwrap();
            let fields: &[&str] = match what { 0 => &["dealer", "commitments", "proof"], 2 => &["epoch", "threshold", "group_public", "verification_shares", "cosigners"], _ => &["id", "secret", "public", "sealed_key", "pq", "sign"] };
            serde_json::to_vec(&as_array(&mut r, &v, fields)).unwrap()
        } else { let mut m = mutate(&mut r, &text); if r.upto(3) == 0 { m = mutate(&mut r, &m) } m };
        t.same(i, "changed", &blood::json(c, what, &odd), &rust::json(c, what, &odd));
        if what == 3 && r.upto(3) == 0 {
            let k = if r.upto(2) == 0 { vec![] } else { number(&mut r, 256) };
            let s = if r.upto(2) == 0 { vec![] } else { whole_share(&mut r, 25519, 1) };
            t.same(i, "with_pq, with_sign", &blood::with(c, &text, &k, &s), &rust::with(c, &text, &k, &s));
            // Out of its parts: the core reads what is left when the share
            // has nothing beside it, then puts these two in.
            if rust::json(c, 3, &text).is_ok() {
                let mut v: serde_json::Value = serde_json::from_slice(&text).unwrap();
                v.as_object_mut().unwrap().retain(|k, _| ["id", "secret", "public"].contains(&k.as_str()));
                t.same(i, "from_parts", &blood::parts(c, &text, &k, &s), &rust::with(c, &serde_json::to_vec(&v).unwrap(), &k, &s));
                t.count("a share from its parts");
            }
        }
    }
    t.finish();
}
#[test]
fn json_p256() { json(256) }
#[test]
fn json_p384() { json(384) }
#[test]
fn json_ed() { json(25519) }

/// serde_json's limit on depth: shares of the root inside each other.
#[test]
fn json_depth() {
    let mut t = Run::new("json-depth", 1);
    let mut r = t.rng(0);
    let one = String::from_utf8(whole_share(&mut r, 25519, 0)).unwrap();
    for c in [256, 384, 25519] {
        let head = String::from_utf8(whole_share(&mut r, c, 0)).unwrap();
        for n in 1..135usize {
            let mut s = one.clone();
            for _ in 1..n { s = format!("{},\"sign\":{s}}}", &one[..one.len() - 1]) }
            let s = format!("{},\"sign\":{s}}}", &head[..head.len() - 1]);
            t.same(n as u64, "nested", &blood::json(c, 3, s.as_bytes()), &rust::json(c, 3, s.as_bytes()));
        }
        for n in [1usize, 126, 127, 128, 1000] {
            // What is passed over has no limit.
            let s = format!("{},\"new\":{}{}}}", &head[..head.len() - 1], "[".repeat(n), "]".repeat(n));
            t.same(n as u64, "passed over", &blood::json(c, 3, s.as_bytes()), &rust::json(c, 3, s.as_bytes()));
        }
    }
    t.finish();
}

/// The core's own stored bytes (known_answers.json, a P-384 key generation of
/// an earlier build): the proofs verify, the same shares come out, and every
/// form is written again as it is.
#[test]
fn known_answers() {
    let text = std::fs::read(concat!(env!("VULTI_CORE_DIR"), "/tests/known_answers.json")).unwrap();
    let v: serde_json::Value = serde_json::from_slice(&text).unwrap();
    let v = &v["p384"];
    let src = std::fs::read_to_string(concat!(env!("VULTI_CORE_DIR"), "/tests/known_answers.rs")).unwrap();
    let ctx = src.split("const CTX: &[u8] = b\"").nth(1).unwrap().split('"').next().unwrap().as_bytes().to_vec();
    let dealings = v["dealings"].as_str().unwrap().as_bytes();
    assert_eq!(blood::json(384, 1, dealings).as_deref(), Ok(dealings));
    for me in 1..=3u8 {
        let got: std::collections::BTreeMap<u8, serde_json::Value> = serde_json::from_str(v["received"][me.to_string()].as_str().unwrap()).unwrap();
        let s: Vec<u8> = got.iter().flat_map(|(d, x)| [vec![*d], blood::group(384, 11, x.to_string().as_bytes(), &[]).unwrap()].concat()).collect();
        let want = v["shares"][me.to_string()].as_str().unwrap().as_bytes();
        let k = blood::dkg_finalize(384, me, 2, None, &[1, 2, 3], &ctx, dealings, &s);
        assert!(k.as_deref() == Ok(want), "device {me}: another share");
        assert!(blood::json(384, 3, want).as_deref() == Ok(want));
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

/// The three pins of dealings in the core's tests/hash_pins.rs ("dealings,
/// P-256" and so on), dealt by Blood from the same numbers.
#[test]
fn hash_pins() {
    let src = std::fs::read_to_string(concat!(env!("VULTI_CORE_DIR"), "/tests/hash_pins.rs")).unwrap();
    let want = |name: &str| src.split(&format!("\"{name}\",")).nth(1).unwrap().split('"').nth(1).unwrap().to_owned();
    let s = stream_of(2, 1 << 14);
    let mut at = 0;
    for (c, name) in [(256, "dealings, P-256"), (384, "dealings, P-384"), (25519, "dealings, Ed25519")] {
        let d: Vec<Vec<u8>> = (1..=3).map(|m| {
            let (o, used) = blood::dkg_deal(c, m, 2, b"hash-pins", &s[at..], &[]);
            at += used as usize;
            o.unwrap()
        }).collect();
        assert_eq!(pin(&array(&d)), want(name));
    }
}

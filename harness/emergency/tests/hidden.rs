//! blood/emergency against vulti-core's emergency.rs: the hidden picture key,
//! restore_pair, and the small functions. How to replay: src/run.rs.

#![allow(unused_must_use)] // `both` compares; its answer is only for more.

use vem_emergency::gen::*;
use vem_emergency::run::{run, Tally};
use vem_emergency::*;

/// The same answer, and the same count of random bytes taken.
fn both(t: &mut Tally, what: &str, op: i64, x: Args) -> Answer {
    let (b, r) = (blood::call(op, x), rust::call(op, x));
    t.count(&format!("{what}: {}", r.0.as_ref().map_or_else(|c| c.to_string(), |a| if a.0 { "ok".into() } else { "no".into() })));
    t.same(what, &b.0, &r.0);
    t.must(what, b.1 == r.1 || r.0 == Err(NO_RANDOM));
    r.0
}

/// The share inside an opened answer, or its refusal.
fn note(t: &mut Tally, a: &Answer) {
    if let Ok((_, b)) = a {
        // epoch (4 + 4), spare, then the code (4 + 8)
        let spare = u32::from_be_bytes(b[8..12].try_into().unwrap()) as usize;
        let at = 12 + spare + 4;
        let c = u64::from_le_bytes(b[at..at + 8].try_into().unwrap());
        let root = b.windows(7).any(|w| w == b"\"sign\":");
        t.count(&if c != 0 { format!("share_for: -{c}") } else { format!("share_for: a share, root={root}") });
    }
}

#[test]
fn small() {
    run("small", 1, 100_000, families, |all, r, t| {
        let n = if r.one_in(20) { r.below(180) as usize } else { 200 };
        let random = r.bytes(n);
        let k: [u8; 16] = r.array();
        both(t, "random", HIDDEN_RANDOM, Args { random: &random, ..Args::default() });
        both(t, "decoy_sealed", DECOY_SEALED, Args { random: &random, ..Args::default() });
        let mut other = k.to_vec();
        if r.one_in(2) {
            other[r.below(16) as usize] ^= 1 << r.below(8);
        }
        both(t, "same", SAME, Args { a: &k, b: &other, ..Args::default() });
        let n = r.below(20) as usize;
        let short = r.bytes(n);
        both(t, "from_bytes", SAME, Args { a: &short, b: &short, ..Args::default() });
        let ids: Vec<u8> = (0..r.below(7)).map(|_| if r.one_in(6) { r.next() as u8 } else { r.below(6) as u8 }).collect();
        both(t, "export_members", MEMBERS_OF, Args { a: &ids, ..Args::default() });
        both(t, "is_key_id", IS_KEY_ID, Args { n: r.below(256), ..Args::default() });

        let f = r.pick(all);
        let id = if r.one_in(4) { 1 + r.below(5) as u8 } else { 4 + r.below(2) as u8 };
        let j = serde_json::to_vec(&changed(r, all, &f.member(id).json)).unwrap();
        let sealed = both(t, "seal", HIDDEN_SEAL, Args { a: &k, b: &j, random: &random, ..Args::default() });
        // What one wrote the other opens (they are the same bytes).
        if let Ok((_, s)) = sealed {
            let own = f.member(1).text();
            let a = both(t, "open", HIDDEN_OPEN, Args { a: &k, b: &s, c: &own, ..Args::default() });
            t.must("it opens", a.is_ok());
        }
    });
}

/// Sealed shares of every sort, for devices of every sort: `open` with
/// `share_for`, and `HiddenKey::share_for`.
#[test]
fn opens() {
    run("opens", 2, 60_000, families, |all, r, t| {
        let f = r.pick(all);
        let own = if r.one_in(12) { r.pick(all) } else { f };
        let mut own = { let i = 1 + r.below(3) as u8; changed(r, all, &own.member(i).json) };
        let k: [u8; 16] = r.array();
        let m = f.member(if r.one_in(6) { 1 + r.below(5) as u8 } else { 4 + r.below(2) as u8 });
        let epoch = if r.one_in(10) { r.below(4) as u32 } else { f.epoch };
        let mut b = body(r, m, epoch);
        let old = r.one_in(4);
        if old {
            b.truncate(84);
        }
        if r.one_in(40) {
            b.truncate(r.below(117) as usize);
        }
        let format = if r.one_in(20) { r.below(7) as u8 } else if old { 3 } else { 4 };
        let id = if r.one_in(12) { r.below(8) as u8 } else { 4 + r.below(2) as u8 };
        let mut s = craft::sealed(&k, format, id, &b, &r.array());
        match r.below(16) {
            0 => {
                let at = r.below(s.len() as u64) as usize;
                s[at] ^= 1 << r.below(8);
            }
            1 => s.truncate(r.below(146) as usize),
            2 => s.push(0),
            3 => s[0] = 3 + r.below(3) as u8,
            _ => {}
        }
        let mut with = k;
        if r.one_in(16) {
            with[r.below(16) as usize] ^= 1;
        }
        let text = serde_json::to_vec(&own).unwrap();
        let a = both(t, "open", HIDDEN_OPEN, Args { a: &with, b: &s, c: &text, ..Args::default() });
        note(t, &a);
        if !r.one_in(12) {
            own["sealed_key"] = s.into();
        }
        let text = serde_json::to_vec(&own).unwrap();
        both(t, "share_for", HIDDEN_SHARE_FOR, Args { a: &with, b: &text, ..Args::default() });
    });
}

/// restore_pair of keys 4 and 5 in either order, of others, of a line that
/// has no point where one is needed, for this vault's key and another's.
#[test]
fn pairs() {
    use p384::elliptic_curve::sec1::ToSec1Point;
    use p384::elliptic_curve::PrimeField;
    run("pairs", 3, 30_000, families, |all, r, t| {
        let f = r.pick(all);
        let k: [u8; 16] = r.array();
        let (mut a, mut b) = (f.member(4).body(f.epoch), f.member(5).body(f.epoch));
        let mut group = f.group.clone();
        match r.below(12) {
            0 => a = f.member(1 + r.below(5) as u8).body(f.epoch),
            1 => b = f.member(5).body(f.epoch ^ 1),
            2 => b = r.pick(all).member(5).body(f.epoch),
            3 => group = r.pick(all).group.clone(),
            4 => {
                // Any two bodies are a pair of the vault whose key they make:
                // with f(1), f(4) or f(5) zero, a point that is none.
                let (s, _) = (f.member(4).x, 0);
                let zero_at = *r.pick(&[1u64, 4, 5]);
                let (z, id) = (p384::Scalar::from(zero_at), |i: u64| p384::Scalar::from(i));
                a[4..52].copy_from_slice(&(s * (id(4) - z)).to_repr());
                b[4..52].copy_from_slice(&(s * (id(5) - z)).to_repr());
                let p = p384::ProjectivePoint::GENERATOR * (s * -z);
                group = p384::PublicKey::from_affine(p.to_affine()).unwrap().to_sec1_point(true).as_bytes().to_vec();
                t.count("a point is none");
            }
            5 => b = a.clone(),
            _ => {}
        }
        if r.one_in(2) {
            std::mem::swap(&mut a, &mut b);
        }
        let format = |b: &mut Vec<u8>, r: &mut Rng| {
            if r.one_in(5) {
                b.truncate(84);
                3
            } else {
                4
            }
        };
        let (fa, fb) = (format(&mut a, r), format(&mut b, r));
        let a = craft::sealed(&k, fa, 4 + r.below(2) as u8, &a, &r.array());
        let b = craft::sealed(&k, fb, 4 + r.below(2) as u8, &b, &r.array());
        both(t, "restore_pair", RESTORE_PAIR, Args { a: &k, b: &a, c: &b, d: &group, ..Args::default() });
    });
}

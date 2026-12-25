//! blood/shares' rng.blood against rng.rs `OsRng`, whose `getrandom` is fed
//! the same bytes (src/lib.rs `system`).
mod common;
use common::*;
use vsh_shares::*;

#[test]
fn numbers_and_fills() {
    // A generator with no bytes makes the real OsRng panic: said once a case.
    std::panic::set_hook(Box::new(|_| {}));
    let mut t = Run::new("rng", 200_000);
    for i in t.all() {
        let mut r = t.rng(i);
        let (kind, n) = match r.upto(3) {
            0 => (4, 4),
            1 => (8, 8),
            _ => (0, 1 + match r.upto(7) { 0 => r.upto(5000), 1 => 254 + r.upto(4), 2 => 510 + r.upto(4), _ => r.upto(100) } as usize),
        };
        // One in sixteen has too few bytes.
        let have = if r.upto(15) == 0 { r.upto(n as u64 - 1) as usize } else { n + r.upto(9) as usize };
        let bytes = r.bytes(have);
        let what = match kind { 4 => "next_u32", 8 => "next_u64", _ => "fill_bytes" };
        t.drawn(i, what, &blood::rng(kind, n, &bytes), &rust::rng(kind, n, &bytes));
    }
    t.finish();
}

/// `System`, the operating system's generator: no comparison with Rust is
/// possible. All of the room is written, up to 5,000 bytes, and no two fills
/// are alike.
#[test]
fn the_systems_generator_fills_all_of_it() {
    let mut seen = std::collections::HashSet::new();
    let mut fills = 0;
    for n in (1..=64).chain([255, 256, 257, 511, 512, 513, 5000]) {
        let mut ever = vec![0u8; n];
        // Every byte is once something else than what lay there: it is
        // left alone 40 times by chance once in 2^320.
        for _ in 0..40 {
            let mut o = vec![0u8; n];
            assert_eq!(blood::system(&mut o), n as i64);
            ever.iter_mut().zip(&o).for_each(|(e, b)| *e |= b);
            if n >= 16 { assert!(seen.insert(o)); }
            fills += 1;
        }
        assert!(ever.iter().all(|b| *b != 0));
    }
    println!("system: {fills} fills");
}

fn scalars(c: i64) {
    let mut t = Run::new(&format!("random-scalar-{c}"), 100_000);
    for i in t.all() {
        let mut r = t.rng(i);
        // Up to four draws, each often at the edge; sometimes too few bytes.
        let mut s = vec![];
        for _ in 0..1 + r.upto(3) { s.extend(stream(&mut r, c, 1, 2)[..if c == 25519 { 64 } else { len(c) }].iter()); }
        if r.upto(15) == 0 { s.truncate(r.upto(s.len() as u64) as usize) }
        t.drawn(i, "Scalar::random", &blood::random_scalar(c, &s), &rust::random_scalar(c, &s));
    }
    t.finish();
}
#[test]
fn scalars_p256() { scalars(256) }
#[test]
fn scalars_p384() { scalars(384) }
#[test]
fn scalars_ed() { scalars(25519) }

//! vectors/behind.tsv and fresh random cases, on both sides. The Blood
//! tests are skipped with a note when its library is not built, unless
//! VB_REQUIRE_BLOOD=1.

use vb_behind::{gen, vectors, Behind, RustRef, Seam};
use vb_kit::Tally;

fn env_u64(name: &str, default: u64) -> u64 {
    match std::env::var(name) {
        Ok(s) => s.parse().unwrap_or_else(|_| panic!("{name}={s} is not a number")),
        Err(_) => default,
    }
}

fn against_the_vectors(u: &dyn Behind) {
    let mut tally = Tally::new();
    for (i, (c, want)) in vectors::read().iter().enumerate() {
        tally.case(c.op(), i + 1, want.as_deref(), c.run(u).as_deref(), None);
    }
    assert!(tally.cases() >= 500);
    tally.assert_clean();
}

#[test]
fn rust_reference_reproduces_the_vectors() {
    against_the_vectors(&RustRef);
}

#[test]
fn c_seam_reproduces_the_vectors() {
    against_the_vectors(&Seam::rust());
}

#[test]
fn the_file_is_the_generators() {
    let kept: Vec<gen::Case> = vectors::read().into_iter().map(|c| c.0).collect();
    assert!(kept == gen::cases(), "run `cargo run --release -p vb-behind --bin vectors`");
}

#[test]
fn blood_reproduces_the_vectors() {
    let Some(blood) = Seam::blood_or_skip() else { return };
    let mut tally = Tally::new();
    for (i, (c, want)) in vectors::read().iter().enumerate() {
        let got = c.run(&blood);
        tally.case(c.op(), i + 1, want.as_deref(), got.as_deref(), blood.take_trap().as_ref());
    }
    println!("Blood against vectors/behind.tsv, {} cases, {} traps:\n{}", tally.cases(), blood.traps(), tally.report());
    tally.assert_clean();
}

#[test]
fn blood_agrees_with_the_reference_on_random_cases() {
    let Some(blood) = Seam::blood_or_skip() else { return };
    let n = env_u64("VB_DIFF_CASES", 10_000) as usize;
    let seed = env_u64("VB_DIFF_SEED", 1);
    let (mut tally, mut none) = (Tally::new(), 0);
    for (i, c) in gen::random_cases(seed, n).iter().enumerate() {
        let want = c.run(&RustRef);
        none += want.is_none() as usize;
        let got = c.run(&blood);
        let trap = blood.take_trap();
        if (want != got || trap.is_some()) && tally.mismatches() < 3 {
            println!("case {}: {}", i + 1, vectors::line(c, want.as_deref()));
        }
        tally.case(c.op(), i + 1, want.as_deref(), got.as_deref(), trap.as_ref());
    }
    println!(
        "Blood against the Rust reference, {n} random cases, seed {seed} ({none} VB_NONE), {} traps:\n{}",
        blood.traps(),
        tally.report()
    );
    tally.assert_clean();
}

/// Vaults of one to six devices: all of the 8^n combinations of marks.
#[test]
fn blood_agrees_on_every_combination_of_watermarks() {
    let Some(blood) = Seam::blood_or_skip() else { return };
    let none = vb_behind::frames::write_deleted(&[]);
    let mut tally = Tally::new();
    for n in 1..=6usize {
        for k in 0..8u64.pow(n as u32) {
            let entries = vb_behind::frames::write_entries(&gen::vault(&gen::marks(n, k)));
            let (want, got) = (RustRef.of_entries(&entries, &none, gen::NOW), blood.of_entries(&entries, &none, gen::NOW));
            tally.case("of_entries", k as usize, want.as_deref(), got.as_deref(), blood.take_trap().as_ref());
        }
    }
    println!("Blood on every combination, one to six devices, {} traps:\n{}", blood.traps(), tally.report());
    tally.assert_clean();
}

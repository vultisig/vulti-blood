//! Fresh random cases, the Blood library against the reference.
//! `VB_DIFF_CASES` (5,000), `VB_DIFF_SEED`.

use vb_csv::{blood::Blood, gen, seam_c::CSeam, Csv, Direct, OPS};
use vb_kit::{Rng, Tally};

fn env(name: &str, or: u64) -> u64 {
    std::env::var(name).ok().map_or(or, |v| v.parse().unwrap())
}

#[test]
fn blood_matches_the_reference() {
    let (cases, seed) = (env("VB_DIFF_CASES", 5000), env("VB_DIFF_SEED", 1));
    let blood = Blood::load();
    let mut r = Rng::new(seed);
    let (mut c, mut b) = (Tally::new(), Tally::new());
    let (mut some, mut rows) = (0, 0);
    for i in 0..cases as usize {
        let input = gen::case(&mut r);
        rows += vb_csv::read_entries(&input).map_or(0, |e| e.len());
        for (op, name) in OPS.iter().enumerate() {
            let want = Direct.call(op, &input).0;
            some += (op == 0 && want.is_some()) as usize;
            let got = CSeam.call(op, &input);
            c.case(name, i, want.as_deref(), got.0.as_deref(), got.1.as_ref());
            if let Some(blood) = &blood {
                let got = blood.call(op, &input);
                b.case(name, i, want.as_deref(), got.0.as_deref(), got.1.as_ref());
            }
        }
    }
    println!("differential, seed {seed}: {some} of {cases} with a result, {rows} entries");
    println!("reference through C:\n{}blood:\n{}", c.report(), b.report());
    c.assert_clean();
    b.assert_clean();
}

/// Documents damaged anywhere: both sides take the same ones, with the same
/// text, and none traps.
#[test]
fn damaged_documents() {
    let Some(blood) = Blood::load() else { return };
    let mut r = Rng::new(env("VB_DIFF_SEED", 1) ^ 0xDA);
    let mut t = Tally::new();
    let mut taken = 0;
    for i in 0..env("VB_DIFF_CASES", 5000) as usize {
        let e = gen::entry(&mut r);
        let mut d = gen::doc(&mut r, &e);
        if r.chance(1, 2) {
            gen::change(&mut r, &mut d);
        }
        for _ in 0..r.below(3) {
            r.damage(&mut d);
        }
        let input = vb_csv::frame(&[d]);
        let want = Direct.export_logins(&input).0;
        taken += want.is_some() as usize;
        let (got, trap) = blood.export_logins(&input);
        t.case(
            "export_logins",
            i,
            want.as_deref(),
            got.as_deref(),
            trap.as_ref(),
        );
    }
    println!("damaged: {taken} taken\n{}", t.report());
    t.assert_clean();
}

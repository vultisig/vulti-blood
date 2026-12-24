//! Fresh random cases, the Blood library against the reference.
//! `VB_DIFF_CASES` (5,000), `VB_DIFF_SEED`.

use vb_csv::{blood::Blood, gen, seam_c::CSeam, Csv, Direct};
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
        let want = Direct.logins_csv(&input).0;
        some += want.is_some() as usize;
        rows += vb_csv::read_entries(&input).map_or(0, |e| e.len());
        let got = CSeam.logins_csv(&input);
        c.case("logins_csv", i, want.as_deref(), got.0.as_deref(), got.1.as_ref());
        if let Some(blood) = &blood {
            let got = blood.logins_csv(&input);
            b.case("logins_csv", i, want.as_deref(), got.0.as_deref(), got.1.as_ref());
        }
    }
    println!("differential, seed {seed}: {some} of {cases} with a result, {rows} entries");
    println!("reference through C:\n{}blood:\n{}", c.report(), b.report());
    c.assert_clean();
    b.assert_clean();
}

/// Documents damaged anywhere, also in what the CSV does not read (which
/// only serde checks, seam/csv.h): never a trap, and what the reference
/// takes, Blood takes with the same text. One exception, counted apart:
/// serde_json does not look at the UTF-8 of a member it skips, Blood does.
#[test]
fn damaged_documents_never_trap() {
    let Some(blood) = Blood::load() else { return };
    let mut r = Rng::new(env("VB_DIFF_SEED", 1) ^ 0xDA);
    let mut t = Tally::new();
    let (mut both, mut neither, mut only_blood, mut skipped_bytes) = (0, 0, 0, 0);
    for i in 0..env("VB_DIFF_CASES", 5000) as usize {
        let e = gen::entry(&mut r);
        let mut d = gen::doc(&mut r, &e);
        r.damage(&mut d);
        let utf8 = std::str::from_utf8(&d).is_ok();
        let input = vb_csv::frame(&[d]);
        let want = Direct.logins_csv(&input).0;
        let (got, trap) = blood.logins_csv(&input);
        if want.is_none() && got.is_some() && trap.is_none() {
            only_blood += 1;
            continue;
        }
        if want.is_some() && got.is_none() && trap.is_none() && !utf8 {
            skipped_bytes += 1;
            continue;
        }
        both += want.is_some() as usize;
        neither += want.is_none() as usize;
        t.case("logins_csv", i, want.as_deref(), got.as_deref(), trap.as_ref());
    }
    println!(
        "damaged: both take {both}, both refuse {neither}, only Blood takes {only_blood}, \
         only the reference takes, not UTF-8 in a skipped member {skipped_bytes}\n{}",
        t.report()
    );
    t.assert_clean();
}

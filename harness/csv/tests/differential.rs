//! Fresh random cases, the Blood library against the reference.
//! `VB_DIFF_CASES` (5,000), `VB_DIFF_SEED`.

use vb_csv::{blood::Blood, gen, seam_c::CSeam, Csv, Direct, OPS};
use vb_kit::{Rng, Tally};
use vulti_core::vault::Entry;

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

/// Login pages whose host is an address, or nearly one, and long ones: two in
/// each export, `VB_DIFF_CASES` exports.
#[test]
fn login_pages() {
    let Some(blood) = Blood::load() else { return };
    let mut r = Rng::new(env("VB_DIFF_SEED", 1) ^ 0x4057);
    let (mut t, mut opened) = (Tally::new(), 0);
    for i in 0..env("VB_DIFF_CASES", 5000) as usize {
        let long = if r.chance(1, 20) { gen::long_page(&mut r) } else { gen::host_page(&mut r) };
        let docs: Vec<Vec<u8>> = [long, gen::host_page(&mut r)]
            .into_iter()
            .map(|p| Entry { id: "a".into(), host: "site".into(), password: "p".into(), login_url: Some(p), ..Entry::default() })
            .map(|e| serde_json::to_vec(&e).unwrap())
            .collect();
        let input = vb_csv::frame(&docs);
        let want = Direct.export_logins(&input).0;
        let text = String::from_utf8_lossy(want.as_deref().unwrap()).into_owned();
        opened += 2 - text.matches("\"https://site\"").count();
        let (got, trap) = blood.export_logins(&input);
        t.case("export_logins", i, want.as_deref(), got.as_deref(), trap.as_ref());
    }
    println!("login pages: {opened} of twice as many are opened\n{}", t.report());
    t.assert_clean();
}

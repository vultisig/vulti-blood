//! The three-way comparison. The Blood tests are skipped with a note when
//! its library is not built, unless VB_REQUIRE_BLOOD=1. The reference
//! runners are built on first use (build-runners.sh; kotlinc and swiftc).

use std::collections::BTreeMap;
use vb_kit::Tally;
use vb_password_import::blood::{vault, Blood};
use vb_password_import::{gen, to_lines, vectors, Answer, Case, Ran, Reference};

fn env(name: &str, default: u64) -> u64 {
    std::env::var(name).map_or(default, |v| v.parse().expect(name))
}

fn randoms() -> Vec<Case> {
    gen::randoms(env("VB_DIFF_SEED", 0xD1FF), env("VB_DIFF_CASES", 5000) as usize)
}

fn read(b: &[u8]) -> Answer {
    Answer::read(b).expect("an answer")
}

fn says(b: &[u8]) -> String {
    format!("{:?}", read(b)).chars().take(600).collect()
}

/// Kotlin beside Swift: counted by what differs first, one example of each.
fn differences(title: &str, cases: &[Case], k: &[Vec<u8>], s: &[Vec<u8>]) -> usize {
    let mut by: BTreeMap<&str, Vec<usize>> = BTreeMap::new();
    for i in 0..cases.len() {
        if k[i] != s[i] {
            by.entry(read(&k[i]).aspect(&read(&s[i]))).or_default().push(i);
        }
    }
    let total = by.values().map(Vec::len).sum();
    println!("{title}: {total} of {} differ", cases.len());
    for (what, at) in &by {
        println!("  {what}: {}, first in \"{}\"", at.len(), cases[at[0]].name);
    }
    total
}

/// Blood against the documented reference, and its login pages against
/// Swift's wherever Swift's logins are the same.
fn compare(title: &str, cases: &[Case], want: &[Vec<u8>], swift: &[Vec<u8>], pages: &[Vec<Option<String>>]) {
    let Some(blood) = Blood::load() else { return };
    let mut t = Tally::new();
    let (mut paged, mut some, mut odd) = (0, 0, 0);
    for (i, c) in cases.iter().enumerate() {
        let got = blood.run(c);
        let bytes = got.as_ref().map(|g| g.0.bytes());
        t.case("import", i, Some(&want[i]), bytes.as_deref(), blood.take_trap().as_ref());
        if bytes.as_ref() != Some(&want[i]) {
            println!("{}: {:?}\n  want {}\n  got  {:?}", c.name, String::from_utf8_lossy(&c.data), says(&want[i]), got.as_ref().map(|g| &g.0));
        }
        if bytes.as_ref() == Some(&swift[i]) {
            let p = &got.as_ref().unwrap().1;
            // White space Swift alone trims from the URL (DIFFERENCES.md 8)
            // leaves the site the same and the address not.
            let trims = ['\u{85}', '\u{200B}', '\u{1C}', '\u{1D}', '\u{1E}', '\u{1F}'];
            if p != &pages[i] && String::from_utf8_lossy(&c.data).contains(trims) {
                odd += 1;
                continue;
            }
            assert_eq!(p, &pages[i], "{}: login pages", c.name);
            paged += p.len();
            some += p.iter().flatten().count();
        }
    }
    println!("{title}: {} cases, {} mismatches, {} traps; login pages of {paged} logins as Swift's ({some} have one), {odd} cases' not\n{}", t.cases(), t.mismatches(), blood.lib.traps(), t.report());
    t.assert_clean();
}

#[test]
fn vectors_are_the_references() {
    let cases = gen::cases();
    let [k, d, s] = [Reference::Kotlin, Reference::Documented, Reference::Swift].map(|r| r.run(&cases));
    let kept = std::fs::read_to_string(vb_kit::repo_root().join("vectors/password_import.tsv")).unwrap();
    assert!(kept == to_lines(&cases, &k, &d, &s), "stale: run the vectors binary");
    assert!(cases.len() >= 600);
}

#[test]
fn kotlin_beside_swift_on_the_vectors() {
    let v = vectors();
    let cases: Vec<Case> = v.iter().map(|v| v.case.clone()).collect();
    let k: Vec<_> = v.iter().map(|v| v.kotlin.clone()).collect();
    let s: Vec<_> = v.iter().map(|v| v.swift.clone()).collect();
    differences("Kotlin and Swift on the vectors", &cases, &k, &s);
    // Each witness shows its difference (15 is in the pages, and one mark
    // makes none).
    for v in v.iter().filter(|v| v.case.name.starts_with("difference ")) {
        let same = v.case.name.contains(" 15 ") || v.case.name.ends_with("after the colon");
        assert_eq!(v.kotlin == v.swift, same, "{}", v.case.name);
    }
}

#[test]
fn blood_on_the_vectors() {
    let v = vectors();
    let cases: Vec<Case> = v.iter().filter(|v| !known(&v.case)).map(|v| v.case.clone()).collect();
    let of = |f: fn(&vb_password_import::Vector) -> Vec<u8>| v.iter().filter(|v| !known(&v.case)).map(f).collect::<Vec<_>>();
    let pages: Vec<_> = v.iter().filter(|v| !known(&v.case)).map(|v| v.pages.clone()).collect();
    compare("Blood on the vectors", &cases, &of(|v| v.documented.clone()), &of(|v| v.swift.clone()), &pages);
    let keeper = v.iter().filter(|v| v.documented != v.kotlin).count();
    println!("(the reference is the documented Kotlin: it differs from the Kotlin as it is on {keeper} of them)");
}

/// The one vector Blood does not follow the Kotlin on, kept apart and
/// checked below.
fn known(c: &Case) -> bool {
    c.name == "difference 5 username newer capital"
}

/// Java 17's Unicode is 13.0, Blood's 18.0: a capital letter added between
/// them has a lower case in one only. Blood answers as Swift.
#[test]
fn known_difference_newer_capitals() {
    let Some(blood) = Blood::load() else { return };
    let v = vectors().into_iter().find(|v| known(&v.case)).unwrap();
    let got = blood.run(&v.case).unwrap().0.bytes();
    assert!(got != v.kotlin && got == v.swift);
}

#[test]
fn all_three_on_random_cases() {
    let cases = randoms();
    let [k, d, s]: [Vec<Ran>; 3] = [Reference::Kotlin, Reference::Documented, Reference::Swift].map(|r| r.run(&cases));
    let answers = |r: &[Ran]| r.iter().map(|r| r.answer.clone()).collect::<Vec<_>>();
    differences("Kotlin and Swift on random cases", &cases, &answers(&k), &answers(&s));
    differences("The Kotlin as it is and as documented", &cases, &answers(&k), &answers(&d));
    let refused = k.iter().filter(|r| r.answer[0] != 1).count();
    println!("{refused} of {} are refused files", cases.len());
    let pages: Vec<_> = s.iter().map(|r| r.pages.clone()).collect();
    compare("Blood on random cases", &cases, &answers(&d), &answers(&s), &pages);
}

/// One byte over the limit, and the limit. Swift's own check is in the app.
#[test]
fn too_large() {
    let mut data = b"url,password\na.com,1\nb.com,".to_vec();
    data.resize(32 << 20, b'x');
    let at = Case { name: "at the limit".into(), data: data.clone(), ..Case::default() };
    data.push(b'x');
    let over = Case { name: "over".into(), data, ..Case::default() };
    let cases = [at, over];
    let k = Reference::Documented.run(&cases);
    let s = Reference::Swift.run(&cases);
    assert_eq!(k[1].answer, [5]);
    assert_eq!((k[0].answer[0], s[0].answer[0], s[1].answer[0]), (1, 1, 1));
    let Some(blood) = Blood::load() else { return };
    for (c, k) in cases.iter().zip(&k) {
        assert!(blood.run(c).unwrap().0.bytes() == k.answer, "{}", c.name);
    }
    assert_eq!(blood.lib.traps(), 0);
}

/// Frames cut short, lengthened and damaged: VB_NONE or a result, no trap.
#[test]
fn malformed_frames_do_not_trap() {
    let Some(blood) = Blood::load() else { return };
    let mut r = vb_kit::Rng::new(7);
    let (mut none, mut some) = (0, 0);
    for c in gen::randoms(77, 300) {
        let read = blood.read(&c.data).unwrap();
        if read[0] != 1 {
            continue;
        }
        let rows = &read[1..];
        let asked = blood.ask(rows).unwrap();
        for _ in 0..10 {
            let mut bad = rows.to_vec();
            match r.below(3) {
                0 => bad.truncate(r.below(bad.len() as u64) as usize),
                1 => bad.push(0),
                _ => r.damage(&mut bad),
            }
            let v = vault(&c.existing);
            // `asked` is no answers frame: refused unless it happens to fit.
            for out in [blood.ask(&bad), blood.plan(&bad, &asked, &v), blood.plan(rows, &bad, &v), blood.plan(rows, &asked, &bad), blood.not_in(&bad, &v), blood.not_in(&v, &bad)] {
                match out {
                    None => none += 1,
                    Some(_) => some += 1,
                }
            }
        }
    }
    println!("damaged frames: {none} refused, {some} answered, {} traps", blood.lib.traps());
    assert_eq!(blood.lib.traps(), 0);
    assert!(none > 0);
}

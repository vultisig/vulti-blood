//! The Blood library against vulti-core's own `password_import`; without the
//! library every test fails.

use std::collections::BTreeMap;
use vb_kit::Tally;
use vb_password_import::blood::{vault, Blood};
use vb_password_import::{gen, odd, rust, to_lines, vectors, Answer, Case, Ran};

fn env(name: &str, default: u64) -> u64 {
    std::env::var(name).map_or(default, |v| v.parse().expect(name))
}

fn seeds() -> Vec<u64> {
    std::env::var("VB_DIFF_SEED").map_or(vec![0xD1FF, 24681357], |s| vec![s.parse().expect("VB_DIFF_SEED")])
}

/// What two answers differ in first.
fn aspect(a: &Ran, b: &Ran) -> &'static str {
    let (x, y) = (Answer::read(&a.answer).expect("an answer"), Answer::read(&b.answer).expect("an answer"));
    if x != y {
        x.aspect(&y)
    } else if a.pages != b.pages {
        "login page"
    } else {
        "id or date"
    }
}

/// Blood's answers beside the reference's: every one the same, no trap. A
/// mismatch says the case's name and what differs, never the input.
fn compare(title: &str, cases: &[Case], want: &[Ran]) {
    let blood = Blood::load().unwrap();
    let mut t = Tally::new();
    let mut by: BTreeMap<&str, (usize, &str)> = BTreeMap::new();
    let (mut new, mut dup, mut rep, mut empty, mut refused) = (0, 0, 0, 0, 0);
    for (i, (c, want)) in cases.iter().zip(want).enumerate() {
        let got = blood.run(c, i);
        let bytes = |r: &Ran| [&r.answer[..], format!("{:?}{:?}", r.pages, r.made).as_bytes()].concat();
        t.case("import", i, Some(&bytes(want)), got.as_ref().map(bytes).as_deref(), blood.take_trap().as_ref());
        if got.as_ref() != Some(want) {
            by.entry(got.as_ref().map_or("no answer", |g| aspect(want, g))).or_insert((0, &c.name)).0 += 1;
        }
        match Answer::read(&want.answer).unwrap() {
            Answer::Refused(_) => refused += 1,
            Answer::Plan { duplicates, unusable, repeated, entries, .. } => {
                (new, dup, rep, empty) = (new + entries.len(), dup + duplicates, rep + repeated, empty + unusable);
            }
        }
    }
    println!(
        "{title}: {} cases, {} mismatches, {} traps ({refused} files refused; {new} new logins, {dup} known, {rep} repeated, {empty} empty)",
        t.cases(), t.mismatches(), blood.lib.traps()
    );
    for (what, (n, first)) in &by {
        println!("  {what}: {n}, first in \"{first}\"");
    }
    assert!(by.is_empty() && blood.lib.traps() == 0, "{title}: they differ");
}

fn reference(cases: &[Case]) -> Vec<Ran> {
    cases.iter().enumerate().map(|(i, c)| rust::file(c, i)).collect()
}

#[test]
fn vectors_are_the_reference() {
    let cases = gen::cases();
    let kept = std::fs::read_to_string(vb_kit::repo_root().join("vectors/password_import.tsv")).unwrap();
    assert!(kept == to_lines(&cases, &reference(&cases)), "stale: run the vectors binary");
    assert!(cases.len() >= 600);
}

#[test]
fn the_vectors() {
    let (cases, want): (Vec<Case>, Vec<Ran>) = vectors().into_iter().unzip();
    compare("the vectors", &cases, &want);
}

/// Every address the site rule turns on, as URL, title and vault host.
#[test]
fn the_site_rule() {
    let cases = gen::rules();
    compare("the site rule", &cases, &reference(&cases));
}

type Kind = (&'static str, fn(u64, usize) -> Vec<Case>);

fn random(what: Kind) {
    let n = env("VB_DIFF_CASES", 5000) as usize;
    for seed in seeds() {
        // Parts, so that a large run holds little.
        for at in (0..n).step_by(10_000) {
            let cases = what.1(seed.wrapping_add(at as u64), (n - at).min(10_000));
            compare(&format!("{}, seed {seed}, from {at}", what.0), &cases, &reference(&cases));
        }
    }
}

#[test]
fn random_exports() {
    random(("random", gen::randoms));
}

#[test]
fn random_letters_whose_case_is_hard() {
    random(("casing", gen::casings));
}

#[test]
fn random_odd_addresses() {
    random(("odd", odd::odd));
}

#[test]
fn random_hosts_near_the_rule() {
    random(("hosts", gen::hosts));
}

/// The rows of an app exchange (`plan_rows`), and logins typed in (`new_login`).
#[test]
fn random_exchanges_and_new_logins() {
    let n = env("VB_DIFF_CASES", 5000) as usize;
    let blood = Blood::load().unwrap();
    for seed in seeds() {
        let mut r = vb_kit::Rng::new(seed ^ 0xE8C);
        let (mut rows, mut logins, mut wrong) = (0, 0, [0; 2]);
        for (i, c) in gen::hosts(seed ^ 1, n).iter().enumerate() {
            let e = gen::exchange(&mut r);
            wrong[0] += (blood.run_rows(&e, &c.existing, &c.later, i) != Some(rust::rows(&e, &c.existing, &c.later, i))) as usize;
            rows += e.len();
            for t in e.iter().take(3) {
                wrong[1] += (blood.new(&t[1], &t[2], &t[0], i) != Some(rust::new(&t[1], &t[2], &t[0], i))) as usize;
                logins += 1;
            }
        }
        println!("exchanges, seed {seed}: {n} cases of {rows} rows, {} mismatches; new logins: {logins} cases, {} mismatches, {} traps", wrong[0], wrong[1], blood.lib.traps());
        assert!(wrong == [0; 2] && blood.lib.traps() == 0);
    }
}

/// Frames cut short, lengthened and damaged, too few random bytes: VB_NONE or a
/// result, no trap.
#[test]
fn malformed_frames_do_not_trap() {
    let blood = Blood::load().unwrap();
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
            let n = r.below(100) as usize;
            let random = r.bytes(16 * n + 3);
            // `asked` is no answers frame: refused unless it happens to fit.
            for out in [
                blood.ask(&bad), blood.plan(&bad, &asked, &v, 1, &random), blood.plan(rows, &bad, &v, 1, &random), blood.plan(rows, &asked, &bad, 1, &random),
                blood.not_in(&bad, &v), blood.not_in(&v, &bad), blood.new_login(&bad, &bad, &bad, 1, &random), blood.new_login(b"a.b", &bad, b"", 1, &random),
            ] {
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
    // One row and no answer but "none": 16 bytes do, 15 do not.
    let (one, answers, none) = ([&[1, 0, 0, 0][..], &[0; 24]].concat(), [1, 0, 0, 0, 0, 0, 0, 0, 0], [0; 4]);
    assert!(blood.plan(&one, &answers, &none, 1, &[7; 16]).is_some());
    assert!(blood.plan(&one, &answers, &none, 1, &[7; 15]).is_none());
    assert!(blood.new_login(b"a.b", &[0], b"", 1, &[7; 16]).is_some() && blood.new_login(b"a.b", &[0], b"", 1, &[7; 15]).is_none());
    assert_eq!(blood.lib.traps(), 0);
}

/// Every character as part of a site and of a username, in files of 400.
#[test]
fn every_character() {
    let all: Vec<char> = (0..=0x10FFFF).filter_map(char::from_u32).collect();
    let cases: Vec<Case> = all
        .chunks(400)
        .map(|part| {
            let mut data = String::from("url,username,password\n");
            for c in part {
                let c = if *c == '"' { "\"\"".to_string() } else { c.to_string() };
                data += &format!("\"a{c}Σ\",\"{c}Σb{c}\",1\n\"www.{c}.b{c}\",,1\n");
            }
            Case { name: format!("characters from U+{:04X}", part[0] as u32), data: data.into(), ..Case::default() }
        })
        .collect();
    compare("every character", &cases, &reference(&cases));
}

/// One byte over the limit, and the limit.
#[test]
fn too_large() {
    let mut data = b"url,password\na.com,1\nb.com,".to_vec();
    data.resize(32 << 20, b'x');
    let at = Case { name: "at the limit".into(), data: data.clone(), ..Case::default() };
    data.push(b'x');
    let over = Case { name: "over".into(), data, ..Case::default() };
    let cases = [at, over];
    let want = reference(&cases);
    assert_eq!((want[0].answer[0], &want[1].answer[..]), (1, &[5][..]));
    compare("the limit", &cases, &want);
}

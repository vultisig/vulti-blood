//! The three-way comparison; without Blood's library every test fails. The
//! reference runners are built on first use (build-runners.sh; kotlinc and
//! swiftc). Off macOS there is no Swift one: Blood is compared with Kotlin's
//! answers as ever, and that Swift's are left out is said.

use std::collections::BTreeMap;
use vb_kit::Tally;
use vb_password_import::blood::{vault, Blood};
use vb_password_import::{gen, to_lines, vectors, Answer, Case, Ran, Reference};

fn env(name: &str, default: u64) -> u64 {
    std::env::var(name).map_or(default, |v| v.parse().expect(name))
}

fn read(b: &[u8]) -> Answer {
    Answer::read(b).expect("an answer")
}

fn says(b: &[u8]) -> String {
    format!("{:?}", read(b)).chars().take(600).collect()
}

/// Kotlin beside Swift: counted by what differs first, one example of each.
fn differences(title: &str, cases: &[Case], k: &[Vec<u8>], s: &[Vec<u8>]) {
    let mut by: BTreeMap<&str, Vec<usize>> = BTreeMap::new();
    for i in 0..cases.len() {
        if k[i] != s[i] {
            by.entry(read(&k[i]).aspect(&read(&s[i]))).or_default().push(i);
        }
    }
    let total: usize = by.values().map(Vec::len).sum();
    println!("{title}: {total} of {} differ", cases.len());
    for (what, at) in &by {
        println!("  {what}: {}, first in \"{}\"", at.len(), cases[at[0]].name);
    }
}

/// Three ways: the apps beside each other, and Blood, answers and login
/// pages, against Kotlin's. Returns the cases on which the apps part.
fn compare(title: &str, cases: &[Case], k: &[Ran], s: Option<&[Ran]>) -> Vec<usize> {
    let answers = |r: &[Ran]| r.iter().map(|r| r.answer.clone()).collect::<Vec<_>>();
    let ka = answers(k);
    let parted: Vec<usize> = match s {
        Some(s) => {
            differences(&format!("Kotlin and Swift, {title}"), cases, &ka, &answers(s));
            (0..cases.len()).filter(|i| k[*i] != s[*i]).collect()
        }
        None => {
            println!("Kotlin and Swift, {title}: NOT COMPARED, Swift's needs a Mac");
            vec![]
        }
    };
    println!("  with login pages: {}; {} are refused files", parted.len(), ka.iter().filter(|a| a[0] != 1).count());
    let Some(blood) = Blood::load() else { return parted };
    let mut t = Tally::new();
    let (mut logins, mut paged) = (0, 0);
    for (i, c) in cases.iter().enumerate() {
        let got = blood.run(c);
        let whole = |a: &[u8], p: &[Option<String>]| {
            let mut a = a.to_vec();
            a.extend(format!("{p:?}").bytes());
            a
        };
        let bytes = got.as_ref().map(|g| whole(&g.0.bytes(), &g.1));
        let want = whole(&k[i].answer, &k[i].pages);
        t.case("import", i, Some(&want), bytes.as_deref(), blood.take_trap().as_ref());
        if bytes.as_ref() != Some(&want) {
            println!("{}: {:?}\n  want {} {:?}\n  got  {:?}", c.name, String::from_utf8_lossy(&c.data), says(&ka[i]), k[i].pages, got);
        }
        logins += k[i].pages.len();
        paged += k[i].pages.iter().flatten().count();
    }
    println!("Blood and Kotlin, {title}: {} cases, {} mismatches, {} traps ({logins} new logins, {paged} with a login page)\n", t.cases(), t.mismatches(), blood.lib.traps());
    t.assert_clean();
    parted
}

/// Kotlin's answers and, on a Mac, Swift's.
fn both(cases: &[Case]) -> (Vec<Ran>, Option<Vec<Ran>>) {
    (Reference::Kotlin.run(cases), cfg!(target_os = "macos").then(|| Reference::Swift.run(cases)))
}

#[test]
fn vectors_are_the_references() {
    let cases = gen::cases();
    let (k, s) = both(&cases);
    // Without Swift, its column is taken from the file: Kotlin's is checked.
    let s = s.unwrap_or_else(|| vectors().into_iter().map(|v| v.swift).collect());
    let kept = std::fs::read_to_string(vb_kit::repo_root().join("vectors/password_import.tsv")).unwrap();
    assert!(kept == to_lines(&cases, &k, &s), "stale: run the vectors binary");
    assert!(cases.len() >= 600);
}

/// The apps agree on every vector, those they once differed on too.
#[test]
fn all_three_on_the_vectors() {
    let (cases, runs): (Vec<Case>, Vec<_>) = vectors().into_iter().map(|v| (v.case, (v.kotlin, v.swift))).unzip();
    let (k, s): (Vec<Ran>, Vec<Ran>) = runs.into_iter().unzip();
    assert_eq!(compare("the vectors", &cases, &k, Some(&s)), [0; 0]);
}

/// Five seeds, each of VB_DIFF_CASES random files and as many more of the
/// characters lower-casing breaks on (5,000 unless set): one answer of all
/// three.
#[test]
fn all_three_on_random_cases() {
    let n = env("VB_DIFF_CASES", 5000) as usize;
    let seeds = std::env::var("VB_DIFF_SEED").map_or(vec![0xD1FF, 24681357, 1, 2, 3], |s| vec![s.parse().expect("VB_DIFF_SEED")]);
    let (mut all, mut parted) = (0, BTreeMap::from([("random", 0), ("casing", 0)]));
    for seed in seeds {
        for (what, cases) in [("random", gen::randoms(seed, n)), ("casing", gen::casings(seed, n))] {
            for (at, part) in cases.chunks(10_000).enumerate() {
                let (k, s) = both(part);
                let here = compare(&format!("{what}, seed {seed}, from {}", at * 10_000), part, &k, s.as_deref());
                for i in &here {
                    println!("{}: {:?}\n  Kotlin {}\n  Swift  {}", part[*i].name, String::from_utf8_lossy(&part[*i].data), says(&k[*i].answer), says(&s.as_ref().unwrap()[*i].answer));
                }
                all += part.len();
                *parted.get_mut(what).unwrap() += here.len();
            }
        }
    }
    println!("{all} cases; the apps part on {parted:?}");
    assert!(parted.values().all(|n| *n == 0));
}

/// Every character as part of a site and of a username, in files of 400.
#[test]
fn all_three_on_every_character() {
    let all: Vec<char> = (0..=0x10FFFF).filter_map(char::from_u32).collect();
    let cases: Vec<Case> = all
        .chunks(400)
        .map(|part| {
            let mut data = String::from("url,username,password\n");
            for c in part {
                let c = if *c == '"' { "\"\"".to_string() } else { c.to_string() };
                data += &format!("\"a{c}Σ\",\"{c}Σb{c}\",1\n");
            }
            Case { name: format!("characters from U+{:04X}", part[0] as u32), data: data.into(), ..Case::default() }
        })
        .collect();
    let (k, s) = both(&cases);
    assert_eq!(compare("every character", &cases, &k, s.as_deref()), [0; 0]);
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
    let (k, s) = both(&cases);
    assert!(s.is_none_or(|s| k == s));
    assert_eq!((k[0].answer[0], &k[1].answer[..]), (1, &[5][..]));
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

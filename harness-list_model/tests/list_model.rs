//! Blood against the rule, the rule against the apps, and every example in
//! DIFFERENCES.md against the app it speaks of. The apps' runners come from
//! build-refs.sh; without them, or the Blood library, a test fails. Off macOS
//! there is Kotlin's alone, and the tests that need both apps are ignored.

use std::rc::Rc;
use vb_kit::{Frame, Tally};
use vb_list_model::compare::{changed, overruled, why, Counts};
use vb_list_model::model::*;
use vb_list_model::refs::{one, ready, Ref, REFS};
use vb_list_model::{gen, rule, vectors, Blood};

fn env(name: &str, d: u64) -> u64 {
    std::env::var(name).ok().map_or(d, |v| v.trim_start_matches("0x").parse().unwrap())
}

fn check(blood: &Blood, tally: &mut Tally, c: &Case) {
    let want = rule::answer(c).frame();
    let got = blood.run(c);
    let no = tally.cases();
    tally.case(OPS[c.ask.op() as usize], no, Some(&want), got.bytes(), blood.lib.take_trap().as_ref());
}

#[test]
fn blood_matches_the_rule_on_random_cases() {
    let Some(blood) = Blood::load() else { return };
    let n = env("VB_DIFF_CASES", 5000) as usize;
    let mut t = Tally::new();
    for (_, c) in gen::cases(env("VB_DIFF_SEED", 0xB100D), n.div_ceil(10), 10, |r, no| if no % 97 == 96 { 800 } else { r.below(70) as usize }) {
        check(&blood, &mut t, &c);
    }
    println!("blood / rule, random\n{}", t.report());
    assert_eq!(blood.lib.traps(), 0);
    t.assert_clean();
}

/// The apps are the specification: where Kotlin and Swift, both as they
/// ship, give one answer, Blood gives it too. Where they part, Blood is with
/// one of them or neither, which is counted. VB_LM_CASES cases a seed.
#[test]
#[cfg_attr(not(target_os = "macos"), ignore = "needs Swift's runner: a Mac")]
fn blood_answers_as_the_apps_where_they_agree() {
    let Some(blood) = Blood::load() else { return };
    if !ready() {
        return;
    }
    let n = env("VB_LM_CASES", 10_000) as usize;
    let mut wrong = vec![];
    let mut all = [0; 6];
    let mut alone = Counts::default();
    for seed in [3340, 424242, 1, 2, 3] {
        let cases: Vec<Case> = gen::cases(seed, n / 10, 10, |r, _| 1 + r.below(60) as usize).into_iter().map(|c| c.1).collect();
        let (k, s) = (Ref::Kotlin.run(&cases), Ref::Swift.run(&cases));
        let mut c = [0; 6];
        for (i, x) in cases.iter().enumerate() {
            let p = |b: &[u8]| Answer::parse(x.ask.op(), b).expect("an answer");
            let (k, s, b) = (p(&k[i]), p(&s[i]), p(blood.run(x).bytes().expect("Blood's answer")));
            if matches!(&x.ask, Ask::View { factor, .. } if factor.0 != 0) {
                // 2FA by kind is only on Apple's.
                c[5] += 1;
                alone.add("all", x, &s, &b);
                continue;
            }
            let not = overruled(&k, &s, &b);
            let same = |a: &Answer, b: &Answer| why(x, a, b).is_empty();
            let class = if !not.is_empty() {
                4
            } else {
                match (same(&k, &b), same(&s, &b)) {
                    (true, true) => 0,
                    (true, _) => 1,
                    (_, true) => 2,
                    _ => 3,
                }
            };
            c[class] += 1;
            if !not.is_empty() {
                wrong.push(format!("seed {seed} case {i}: {not:?}"));
            }
        }
        println!("seed {seed}: {} cases: all three alike {}, Blood as Kotlin {}, as Swift {}, all differ {}; the apps agree and Blood differs {}; 2FA by kind {}", cases.len(), c[0], c[1], c[2], c[3], c[4], c[5]);
        for (a, c) in all.iter_mut().zip(c) {
            *a += c;
        }
    }
    println!("all seeds: {all:?}\n{}", alone.report("2FA by kind, Swift / Blood"));
    assert_eq!(blood.lib.traps(), 0);
    assert!(wrong.is_empty(), "{} cases, the first: {:#?}", wrong.len(), &wrong[..wrong.len().min(5)]);
}

#[test]
fn blood_matches_the_rule_on_five_thousand_entries() {
    let Some(blood) = Blood::load() else { return };
    let v = Rc::new(gen::long_vault(5000));
    let mut r = vb_kit::Rng::new(77);
    let mut t = Tally::new();
    for _ in 0..60 {
        let ask = gen::ask(&mut r, &v, gen::Script::World);
        check(&blood, &mut t, &Case { vault_no: 0, vault: v.clone(), ask });
    }
    println!("blood / rule, 5,000 entries\n{}", t.report());
    assert_eq!(blood.lib.traps(), 0);
    t.assert_clean();
}

/// A file's size as it is written, at every number about each place where the
/// words change: random sizes seldom fall on one.
#[test]
fn sizes_about_every_boundary() {
    let Some(blood) = Blood::load() else { return };
    let mut sizes: Vec<u64> = (0..2_100).collect();
    for edge in [10_000u64, 99_500, 100_000, 999_499, 1_000_000, 1_050_000, 1_950_000, 9_950_000, 10_000_000, 999_950_000, 1_000_000_000, u32::MAX as u64, 1 << 53, u64::MAX - 60] {
        sizes.extend(edge - 60..=edge + 60);
    }
    let mut t = Tally::new();
    let vault = Rc::new(vec![]);
    for size in &sizes {
        for point in [".", ","] {
            let ask = Ask::Text { title: "a".into(), file: "a.pdf".into(), size: *size, point: point.into() };
            check(&blood, &mut t, &Case { vault_no: 0, vault: vault.clone(), ask });
        }
    }
    println!("blood / rule, {} sizes\n{}", sizes.len(), t.report());
    assert_eq!(blood.lib.traps(), 0);
    t.assert_clean();
}

/// The file of golden answers: the rule and Blood both give its third
/// column, and the apps, when their runners are built, their own.
#[test]
fn vectors() {
    let b = std::fs::read(vb_kit::repo_root().join("vectors/list_model.bin")).expect("vectors/list_model.bin");
    let (vaults, all) = vectors::read(&b).expect("the file reads");
    let cases = vectors::cases();
    assert_eq!(cases.len(), all.len());
    assert!(all.len() >= 600);
    for (c, v) in cases.iter().zip(&all) {
        assert!(vaults[v.vault] == seam_vault(&c.vault) && v.ask == c.ask.frame(), "the generator changed: write the vectors again");
        assert_eq!(rule::answer(c).frame(), v.rule);
    }
    if let Some(blood) = Blood::load() {
        let mut t = Tally::new();
        let mut counts = [Counts::default(), Counts::default()];
        for (c, v) in cases.iter().zip(&all) {
            let out = blood.raw(v.op, &vaults[v.vault], &v.ask);
            let got = out.bytes().unwrap_or(&[]);
            t.case(OPS[v.op as usize], t.cases(), Some(&v.rule), Some(got), blood.lib.take_trap().as_ref());
            let p = |b: &[u8]| Answer::parse(v.op, b).unwrap();
            for (i, app) in [&v.kotlin, &v.swift].into_iter().enumerate() {
                if i == 0 && matches!(&c.ask, Ask::View { factor, .. } if factor.0 != 0) {
                    continue; // 2FA by kind: not on Android
                }
                counts[i].add("all", c, &p(got), &p(app));
            }
        }
        println!("blood / rule, vectors\n{}", t.report());
        println!("{}{}", counts[0].report("blood / Kotlin, vectors"), counts[1].report("blood / Swift, vectors"));
        assert_eq!(blood.lib.traps(), 0);
        t.assert_clean();
        // A departure is one of DIFFERENCES.md's, or the comparison is wrong.
        assert!(counts.iter().all(|c| c.by.keys().all(|k| k.0 != "filter" && k.0 != "menu options" && k.0 != "recents")));
    }
    if ready() {
        for &r in REFS {
            let now = r.run(&cases);
            let same = now.iter().zip(&all).filter(|(a, v)| **a == if r == Ref::Kotlin { v.kotlin.clone() } else { v.swift.clone() }).count();
            println!("{r:?} runner / vectors: {same} of {} the same", all.len());
            assert_eq!(same, all.len());
        }
    }
}

/// vectors/list_model.before.bin is the file as it was while the rule was the
/// port's author's: made from the apps before harden-apps, with the answers
/// Blood gave then. These are the answers that changed, each with why; the
/// other 674 of 720 stand.
#[test]
fn what_changed_since_the_first_rule() {
    const WHY: [(&str, &[&str], &[usize]); 5] = [
        (
            "folders alike but for case: a small letter first, as both apps now have it (Kotlin's was its hash set's order)",
            &["subfolders", "move targets"],
            &[
                20, 24, 30, 32, 35, 38, 50, 80, 142, 147, 156, 232, 236, 239, 311, 332, 364, 386, 485, 564, 565, 628, 643, 644, 648, 649, 650, 659,
                666, 685, 695, 708, 717, 718,
            ],
        ),
        (
            "emoji before full-width letters: Kotlin's order, by UTF-16 unit",
            &["rows", "groups", "recent first", "sections"],
            &[74, 235, 358, 581, 676, 702, 706, 707, 709],
        ),
        ("files: \"ı\" as \"i\", Kotlin's case-insensitive order", &["found files"], &[311, 718]),
        ("letters are Swift's: \"ẞ\" under S, \"Ǆ\" under #", &["sections"], &[73, 599]),
        ("a label of the user's spelled \"Finance\" is not the built-in \"finance\": the core's menu, both apps", &["rows", "groups", "recent first"], &[197]),
    ];
    let Some(blood) = Blood::load() else { return };
    let b = std::fs::read(vb_kit::repo_root().join("vectors/list_model.before.bin")).expect("vectors/list_model.before.bin");
    let (vaults, all) = vectors::read(&b).expect("the file reads");
    let mut n = 0;
    for (i, v) in all.iter().enumerate() {
        let mut ask = v.ask.clone();
        if v.op == 4 {
            // Asked since: the decimal mark.
            ask.extend([1, 0, 0, 0, b'.']);
        }
        let out = blood.raw(v.op, &vaults[v.vault], &ask);
        let p = |b: &[u8]| Answer::parse(v.op, b).unwrap();
        let parts = changed(&p(&v.rule), &p(out.bytes().expect("an answer")));
        let may: Vec<&str> = WHY.iter().filter(|w| w.2.contains(&i)).flat_map(|w| w.1.iter().copied()).collect();
        assert_eq!(parts.is_empty(), may.is_empty(), "case {i}: {parts:?}");
        assert!(parts.iter().all(|p| may.contains(p)), "case {i}: {parts:?}");
        n += !parts.is_empty() as usize;
    }
    for (why, _, cases) in WHY {
        println!("{}: {why}", cases.len());
    }
    println!("{n} of {} answers changed", all.len());
    assert_eq!((n, all.len()), (46, 720));
}

/// Letters whose other case is new in Unicode 18.
fn new_in_18(c: char) -> bool {
    let other = c.to_lowercase().chain(c.to_uppercase()).find(|x| *x != c).unwrap_or(c);
    [c, other].iter().any(|c| matches!(*c as u32, 0xA7DD | 0xA7E2 | 0xAB6C | 0xAB6D | 0x1DF40..=0x1DF95))
}

/// Every character alone, as a title and as a file's ending. The 41 on which
/// the apps agree and Blood does not are letters whose other case is new in
/// Unicode 18, which Blood has and the apps' systems not yet.
#[test]
#[cfg_attr(not(target_os = "macos"), ignore = "needs Swift's runner: a Mac")]
fn every_character_as_the_apps_where_they_agree() {
    let Some(blood) = Blood::load() else { return };
    if !ready() {
        return;
    }
    let none = Rc::new(vec![]);
    let all: Vec<char> = (0..=0x10FFFFu32).filter_map(char::from_u32).collect();
    let text = |c: &char| Ask::Text { title: c.to_string(), file: format!("a.{c}"), size: 1, point: ".".into() };
    let cases: Vec<Case> = all.iter().map(|c| Case { vault_no: 0, vault: none.clone(), ask: text(c) }).collect();
    let (k, s) = (Ref::Kotlin.run(&cases), Ref::Swift.run(&cases));
    let mut differ = 0;
    for (i, c) in all.iter().enumerate() {
        let p = |b: &[u8]| Answer::parse(4, b).unwrap();
        let not = overruled(&p(&k[i]), &p(&s[i]), &p(blood.run(&cases[i]).bytes().unwrap()));
        assert!(not.is_empty() || new_in_18(*c), "U+{:04X}: {not:?}", *c as u32);
        differ += !not.is_empty() as usize;
    }
    println!("{} characters, {differ} not as both apps", all.len());
    assert_eq!(differ, 41);
}

/// Folders alike but for one character's case, for every character that has
/// another: which of two comes first.
#[test]
#[cfg_attr(not(target_os = "macos"), ignore = "needs Swift's runner: a Mac")]
fn folders_alike_but_for_case_as_the_apps_where_they_agree() {
    let Some(blood) = Blood::load() else { return };
    if !ready() {
        return;
    }
    let mut alike = std::collections::BTreeMap::<String, Vec<char>>::new();
    for c in (0..=0x10FFFFu32).filter_map(char::from_u32) {
        alike.entry(rule::caseless(&c.to_string())).or_default().push(c);
    }
    let sets: Vec<Vec<char>> = alike.into_values().filter(|v| v.len() > 1).collect();
    let files = |extra: Vec<String>| Ask::Files {
        folder: String::new(), query: String::new(), extra, from: String::new(), to: String::new(), parent: String::new(), name: String::new(), same: None,
    };
    let cases: Vec<Case> = sets.iter().map(|v| one(vec![], files(v.iter().map(|c| format!("a{c}b")).collect()))).collect();
    let (k, s) = (Ref::Kotlin.run(&cases), Ref::Swift.run(&cases));
    let (mut apart, mut wrong, mut new) = (vec![], vec![], 0);
    for (i, set) in sets.iter().enumerate() {
        let p = |b: &[u8]| Answer::parse(cases[i].ask.op(), b).unwrap();
        let (k, s, b) = (p(&k[i]), p(&s[i]), p(blood.run(&cases[i]).bytes().unwrap()));
        let say = |a: &Answer| if let Answer::Files(f) = a { f.subfolders.join(" ") } else { unreachable!() };
        let line = format!("{:04X?}: Kotlin {}, Swift {}, Blood {}", set.iter().map(|c| *c as u32).collect::<Vec<_>>(), say(&k), say(&s), say(&b));
        if !overruled(&k, &s, &b).is_empty() {
            if set.iter().all(|c| new_in_18(*c)) {
                new += 1;
                continue;
            }
            wrong.push(line);
        } else if k != s {
            apart.push(line);
        }
    }
    println!("{} sets of letters alike but for case; the apps part on {}", sets.len(), apart.len());
    println!("{}", apart.join("\n"));
    println!("the apps agree and Blood differs on {} and {new} new in Unicode 18\n{}", wrong.len(), wrong.join("\n"));
    assert_eq!(wrong, [""; 0]);
}

/// The port's Final_Sigma (`text.label_key`) against the core's own
/// `label_menu`, by Rust's `to_lowercase`: every character of the first two
/// planes before, between and after a sigma, each label beside its lower case,
/// which has to be the same label.
#[test]
fn labels_with_a_sigma_are_the_cores() {
    let Some(blood) = Blood::load() else { return };
    let all: Vec<char> = (0..0x20000u32).chain(0xE0000..0xE0200).filter_map(char::from_u32).collect();
    let mut t = Tally::new();
    for part in all.chunks(10) {
        let mut v = vec![];
        for c in part {
            for text in [format!("A{c}Σ"), format!("{c}Σ"), format!("AΣ{c}B"), format!("AΣ{c}")] {
                v.push(label(&format!("{}", v.len()), &text));
                v.push(label(&format!("{}", v.len()), &text.to_lowercase()));
            }
        }
        check(&blood, &mut t, &view(v, "", LABEL, ALL));
    }
    println!("{} characters\n{}", all.len(), t.report());
    t.assert_clean();
}

/// What the apps may differ from the rule in is only what DIFFERENCES.md
/// lists for each: anything else is a mistake in one of the three.
#[test]
fn apps_depart_from_the_rule_only_as_documented() {
    if !ready() {
        return;
    }
    let cases: Vec<Case> = gen::cases(0xD0C, 500, 10, |r, _| 1 + r.below(60) as usize).into_iter().map(|c| c.1).collect();
    for &r in REFS {
        let mut t = Counts::default();
        for (c, b) in cases.iter().zip(r.run(&cases)) {
            if r == Ref::Kotlin && matches!(&c.ask, Ask::View { factor, .. } if factor.0 != 0) {
                continue;
            }
            t.add("all", c, &Answer::parse(c.ask.op(), &b).unwrap(), &rule::answer(c));
        }
        println!("{}", t.report(&format!("{r:?} / rule")));
        let not: &[&str] = match r {
            // Letters: nothing else.
            Ref::Kotlin => &[
                "file type", "file order: numbers", "file order: accents and other scripts", "file order: one text but for case", "folder order: one text but for case", "folder order: numbers",
                "folder order: accents and other scripts", "row order: characters above U+FFFF", "row order: decomposed accents", "row order: other letters",
                "groups: rows put together or apart", "groups: their order or heading", "search: text matching", "files: search matching", "site page: order",
            ],
            Ref::Swift => &["letter of a title", "letter sections: another letter", "folder order: one text but for case"],
        };
        for w in ["filter", "menu options", "recents", "2FA by kind: choices", "site page: which logins", "folders: which there are", "another kind of answer", "search: notes of a login or file",
            "search: 2FA address or number", "2FA filter: a second factor kept elsewhere", "file size words", "label group lost its row", "lowercase text",
            "trimmed text", "query of line breaks or odd spaces", "filter offered for a second factor alone", "groups: the key only (not shown)"].iter().chain(not) {
            assert!(t.by.keys().all(|k| k.0 != *w), "{r:?}: {w}: {:?}", t.first.get(w));
        }
    }
}

fn login(id: &str, host: &str, user: &str) -> Entry {
    Entry { id: id.into(), host: host.into(), username: user.into(), password: "p".into(), ..Default::default() }
}
fn label(id: &str, l: &str) -> Entry {
    Entry { label: l.into(), ..login(id, &format!("{id}.com"), "") }
}
fn doc(id: &str, name: &str) -> Entry {
    Entry { id: id.into(), file: Some(File { label: name.into(), name: name.into(), folder: String::new() }), ..Default::default() }
}
fn view(v: Vec<Entry>, query: &str, sort: u8, filter: u8) -> Case {
    one(v, Ask::View { query: query.into(), sort, filter, factor: Factor::default(), only: None, used: vec![] })
}

/// Each example of DIFFERENCES.md: what Kotlin, Swift and the rule list.
#[test]
fn the_examples_in_differences_md() {
    let sms = || Entry { second: Some(("sms".into(), "0400 111 222".into())), ..login("a", "x.com", "u") };
    let noted = || Entry { notes: "old bank".into(), ..login("a", "x.com", "u") };
    let users = |a: &str, b: &str| vec![login("a", "x.com", a), login("b", "x.com", b)];
    let note = Entry { id: "a".into(), item: Some(Item { kind: "note".into(), title: "ΟΔΟΣ".into(), ..Default::default() }), ..Default::default() };
    type Rows = &'static [u32];
    // name, case, Kotlin, Swift, rule
    let list: Vec<(&str, Case, Rows, Rows, Rows)> = vec![
        // The apps differed on these until they were made to agree.
        ("a second factor kept elsewhere", view(vec![sms()], "", NAME, CODES), &[0], &[0], &[0]),
        ("its number searched", view(vec![sms()], "0400111222", NAME, ALL), &[0], &[0], &[0]),
        ("notes of a login", view(vec![noted()], "bank", NAME, ALL), &[], &[], &[]),
        ("a line break searched", view(vec![login("a", "x.com", "u")], "\n", NAME, ALL), &[0], &[0], &[0]),
        ("sigma in the middle", view(users("οδοσ1", "x"), "οδος", NAME, ALL), &[0], &[0], &[0]),
        ("zero width space", view(users("bob", "x"), "\u{200b}bob", NAME, ALL), &[0], &[0], &[0]),
        ("labels alike to the core", view(vec![label("a", "İx"), label("b", "i\u{307}x")], "", LABEL, ALL), &[0, 1], &[0, 1], &[0, 1]),
        ("a note in Greek capitals", view(vec![note], "ΟΔΟΣ", NAME, ALL), &[0], &[0], &[0]),
        ("fractions are no address", view(vec![login("a", "½.¼", "")], "¼", NAME, ALL), &[], &[], &[]),
        // And still do on these.
        ("7 emoji and full width", view(users("Ａ", "😀"), "", NAME, ALL), &[1, 0], &[0, 1], &[1, 0]),
        ("8 decomposed", view(users("f", "e\u{301}clair"), "", NAME, ALL), &[1, 0], &[0, 1], &[1, 0]),
        ("11 thumbs", view(users("👍🏽", "x"), "👍", NAME, ALL), &[0], &[], &[0]),
        ("11 family", view(users("👨‍👩‍👧", "x"), "👩", NAME, ALL), &[0], &[], &[0]),
        ("11 heart", view(users("❤️", "x"), "❤", NAME, ALL), &[0], &[], &[0]),
        ("12 hidden", view(vec![login("a", ".hidden", "")], "hidden", NAME, ALL), &[], &[0], &[]),
    ];
    let blood = Blood::load();
    let cases: Vec<Case> = list.iter().enumerate().map(|(i, l)| Case { vault_no: i, ..l.1.clone() }).collect();
    let rows = |c: &Case, b: &[u8]| match Answer::parse(c.ask.op(), b).unwrap() {
        Answer::View(v) => v.visible,
        _ => unreachable!(),
    };
    for (l, c) in list.iter().zip(&cases) {
        assert_eq!(rows(c, &rule::answer(c).frame()), l.4, "rule: {}", l.0);
        if let Some(b) = &blood {
            assert_eq!(rows(c, b.run(c).bytes().unwrap()), l.4, "Blood: {}", l.0);
        }
    }
    if !ready() {
        return;
    }
    // Swift's only on a Mac.
    let both = |cases: &[Case]| (Ref::Kotlin.run(cases), REFS.contains(&Ref::Swift).then(|| Ref::Swift.run(cases)));
    let (k, s) = both(&cases);
    for (i, l) in list.iter().enumerate() {
        assert_eq!(rows(&cases[i], &k[i]), l.2, "Kotlin: {}", l.0);
        if let Some(s) = &s {
            assert_eq!(rows(&cases[i], &s[i]), l.3, "Swift: {}", l.0);
        }
    }

    // Headings, on which all three now agree; and 9.
    let two = |a: &str, b: &str| view(vec![label("a", a), label("b", b)], "", LABEL, ALL);
    let g = |s: &str, r: &[u32]| (s.to_string(), r.to_vec());
    let c = [
        (view(users("ΟΔΟΣ", "οδος"), "", USERNAME, ALL), vec![g("ΟΔΟΣ", &[0, 1])]),
        (two("ΟΔΟΣ", "οδος"), vec![g("ΟΔΟΣ", &[0, 1])]),
        (two("i", "ı"), vec![g("i", &[0]), g("ı", &[1])]),
        (two("Finance", "finance"), vec![g("finance", &[1]), g("Finance", &[0])]),
        (view(users("éa", "e\u{301}a"), "", USERNAME, ALL), vec![g("e\u{301}a", &[1]), g("éa", &[0])]),
    ];
    let cases: Vec<Case> = c.iter().enumerate().map(|(i, c)| Case { vault_no: i, ..c.0.clone() }).collect();
    let heads = |b: &[u8]| match Answer::parse(0, b).unwrap() {
        Answer::View(v) => v.groups.into_iter().map(|g| (g.1, g.2)).collect::<Vec<_>>(),
        _ => unreachable!(),
    };
    let (k, s) = both(&cases);
    for (i, (_, want)) in c.iter().enumerate() {
        assert_eq!(&heads(&rule::answer(&cases[i]).frame()), want, "rule: {i}");
        assert_eq!(&heads(&k[i]), want, "Kotlin: {i}");
        if let Some(s) = &s {
            assert_eq!(&heads(&s[i]) == want, i < 4, "Swift: {i}");
        }
    }

    // Files: 1-3.
    let files = |a: &str, b: &str| {
        one(vec![doc("a", a), doc("b", b)], Ask::Files {
            folder: String::new(), query: String::new(), extra: vec![], from: String::new(), to: String::new(),
            parent: String::new(), name: String::new(), same: None,
        })
    };
    let c: Vec<Case> = [("file10", "file2"), ("Taxes", "École"), ("a b", "a-b"), ("a_b", "a-b"), ("Tax", "tax")]
        .iter().enumerate().map(|(i, (a, b))| Case { vault_no: i, ..files(a, b) }).collect();
    let inside = |v: Vec<Vec<u8>>| v.iter().map(|b| match Answer::parse(2, b).unwrap() {
        Answer::Files(f) => f.inside,
        _ => unreachable!(),
    }).collect::<Vec<_>>();
    let (k, s) = both(&c);
    let (k, s, r) = (inside(k), s.map(inside), inside(c.iter().map(|c| rule::answer(c).frame()).collect()));
    println!("files: Kotlin {k:?}\n Swift {s:?}\n rule {r:?}");
    assert_eq!(k, r);
    if let Some(s) = s {
        assert_eq!((&s[0][..], &s[1][..], &s[4][..]), (&[1, 0][..], &[1, 0][..], &[1, 0][..]));
    }
}

#[test]
fn frames_that_do_not_read() {
    let Some(blood) = Blood::load() else { return };
    let (_, c) = gen::cases(5, 4, 10, |_, _| 6).pop().unwrap();
    let vault = seam_vault(&c.vault);
    let asks: Vec<(u8, Vec<u8>)> = gen::cases(5, 4, 10, |_, _| 6).iter().map(|c| (c.1.ask.op(), c.1.ask.frame())).collect();
    let mut n = 0;
    for (op, ask) in &asks {
        for cut in 0..ask.len() {
            assert!(blood.raw(*op, &vault, &ask[..cut]).bytes().is_none());
            n += 1;
        }
        let mut long = ask.clone();
        long.push(0);
        assert!(blood.raw(*op, &vault, &long).bytes().is_none());
    }
    let (op, ask) = &asks[0];
    for cut in 0..vault.len() {
        assert!(blood.raw(*op, &vault[..cut], ask).bytes().is_none());
        n += 1;
    }
    // A count far past the end, and text that is not UTF-8.
    assert!(blood.raw(*op, &[255, 255, 255, 255], ask).bytes().is_none());
    let mut f = Frame::new();
    f.bytes(&[0xC3]).str("").u64(1);
    assert!(blood.raw(4, &[0, 0, 0, 0], &f.0).bytes().is_none());
    println!("{n} cut frames refused");
    assert_eq!(blood.lib.traps(), 0);
}

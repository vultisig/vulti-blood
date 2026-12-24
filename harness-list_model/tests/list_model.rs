//! Blood against the rule, the rule against the apps, and every example in
//! DIFFERENCES.md against the app it speaks of. The apps' runners come from
//! build-refs.sh; without them (or the Blood library) a test says so and
//! passes, unless VB_REQUIRE_BLOOD=1.

use std::rc::Rc;
use vb_kit::{Frame, Tally};
use vb_list_model::compare::Counts;
use vb_list_model::model::*;
use vb_list_model::refs::{one, Ref, REFS};
use vb_list_model::{gen, rule, vectors, Blood};

fn env(name: &str, d: u64) -> u64 {
    std::env::var(name).ok().map_or(d, |v| v.trim_start_matches("0x").parse().unwrap())
}

fn refs_built() -> bool {
    if REFS.iter().all(|r| r.built()) {
        return true;
    }
    assert!(std::env::var("VB_REQUIRE_BLOOD").as_deref() != Ok("1"), "run harness-list_model/build-refs.sh");
    println!("reference runners not built: skipped");
    false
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
    if refs_built() {
        for r in REFS {
            let now = r.run(&cases);
            let same = now.iter().zip(&all).filter(|(a, v)| **a == if r == Ref::Kotlin { v.kotlin.clone() } else { v.swift.clone() }).count();
            println!("{r:?} runner / vectors: {same} of {} the same", all.len());
            assert_eq!(same, all.len());
        }
    }
}

/// What the apps may differ from the rule in is only what DIFFERENCES.md
/// lists for each: anything else is a mistake in one of the three.
#[test]
fn apps_depart_from_the_rule_only_as_documented() {
    if !refs_built() {
        return;
    }
    let cases: Vec<Case> = gen::cases(0xD0C, 500, 10, |r, _| 1 + r.below(60) as usize).into_iter().map(|c| c.1).collect();
    for r in REFS {
        let mut t = Counts::default();
        for (c, b) in cases.iter().zip(r.run(&cases)) {
            if r == Ref::Kotlin && matches!(&c.ask, Ask::View { factor, .. } if factor.0 != 0) {
                continue;
            }
            t.add("all", c, &Answer::parse(c.ask.op(), &b).unwrap(), &rule::answer(c));
        }
        println!("{}", t.report(&format!("{r:?} / rule")));
        let not: &[&str] = match r {
            Ref::Kotlin => &["search: notes of a login or file", "file size words", "file type", "file order: numbers", "row order: decomposed accents"],
            Ref::Swift => &["2FA filter: a second factor kept elsewhere", "search: 2FA address or number", "label group lost its row", "row order: characters above U+FFFF"],
        };
        for w in ["filter", "menu options", "recents", "2FA by kind: choices", "site page: which logins", "folders: which there are", "another kind of answer"].iter().chain(not) {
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
        ("1 filter 2FA", view(vec![sms()], "", NAME, CODES), &[], &[0], &[0]),
        ("2 search a number", view(vec![sms()], "0400111222", NAME, ALL), &[], &[0], &[0]),
        ("3 search notes", view(vec![noted()], "bank", NAME, ALL), &[], &[0], &[]),
        ("6 search a line break", view(vec![login("a", "x.com", "u")], "\n", NAME, ALL), &[0], &[], &[0]),
        ("8 emoji and full width", view(users("Ａ", "😀"), "", NAME, ALL), &[1, 0], &[0, 1], &[0, 1]),
        ("9 decomposed", view(users("f", "e\u{301}clair"), "", NAME, ALL), &[1, 0], &[0, 1], &[1, 0]),
        ("10 thumbs", view(users("👍🏽", "x"), "👍", NAME, ALL), &[0], &[], &[0]),
        ("10 family", view(users("👨‍👩‍👧", "x"), "👩", NAME, ALL), &[0], &[], &[0]),
        ("10 heart", view(users("❤️", "x"), "❤", NAME, ALL), &[0], &[], &[0]),
        ("11 sigma in the middle", view(users("οδοσ1", "x"), "οδος", NAME, ALL), &[], &[], &[0]),
        ("12 zero width space", view(users("bob", "x"), "\u{200b}bob", NAME, ALL), &[], &[0], &[]),
        ("15 hidden", view(vec![login("a", ".hidden", "")], "hidden", NAME, ALL), &[], &[0], &[]),
        ("15 number to Swift", view(vec![login("a", "½.¼", "")], "¼", NAME, ALL), &[], &[0], &[]),
        ("bug 1", view(vec![label("a", "İx"), label("b", "i\u{307}x")], "", LABEL, ALL), &[0], &[0, 1], &[0, 1]),
        ("bug 5", view(vec![note], "ΟΔΟΣ", NAME, ALL), &[0], &[], &[0]),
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
    if !refs_built() {
        return;
    }
    let (k, s) = (Ref::Kotlin.run(&cases), Ref::Swift.run(&cases));
    for (i, l) in list.iter().enumerate() {
        assert_eq!(rows(&cases[i], &k[i]), l.2, "Kotlin: {}", l.0);
        assert_eq!(rows(&cases[i], &s[i]), l.3, "Swift: {}", l.0);
    }

    // Headings: 11, bugs 2 and 3.
    let two = |a: &str, b: &str| view(vec![label("a", a), label("b", b)], "", LABEL, ALL);
    let c = [
        Case { vault_no: 0, ..view(users("ΟΔΟΣ", "οδος"), "", USERNAME, ALL) },
        Case { vault_no: 1, ..two("ΟΔΟΣ", "οδος") },
        Case { vault_no: 2, ..two("i", "ı") },
    ];
    let heads = |b: &[u8]| match Answer::parse(0, b).unwrap() {
        Answer::View(v) => v.groups.into_iter().map(|g| (g.1, g.2)).collect::<Vec<_>>(),
        _ => unreachable!(),
    };
    let g = |s: &str, r: &[u32]| (s.to_string(), r.to_vec());
    let (k, s): (Vec<_>, Vec<_>) = (Ref::Kotlin.run(&c), Ref::Swift.run(&c));
    let r: Vec<_> = c.iter().map(|c| rule::answer(c).frame()).collect();
    println!("headings: Kotlin {:?}\n Swift {:?}\n rule {:?}", k.iter().map(|b| heads(b)).collect::<Vec<_>>(), s.iter().map(|b| heads(b)).collect::<Vec<_>>(), r.iter().map(|b| heads(b)).collect::<Vec<_>>());
    assert_eq!(heads(&k[0]).len(), 1);
    assert_eq!(heads(&s[0]).len(), 2);
    assert_eq!(heads(&r[0]).len(), 1);
    assert_eq!(heads(&k[1]), [g("ΟΔΟΣ", &[0, 1])]);
    assert_eq!(heads(&s[1]).last().unwrap().0, "", "one of the two under No label");
    assert_eq!(heads(&r[1]), [g("ΟΔΟΣ", &[0, 1])]);
    assert_eq!(heads(&k[2]).len(), 1);
    assert_eq!(heads(&s[2]).len(), 2);
    assert_eq!(heads(&r[2]).len(), 2);

    // Files: 16-19.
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
    let (k, s, r) = (inside(Ref::Kotlin.run(&c)), inside(Ref::Swift.run(&c)), inside(c.iter().map(|c| rule::answer(c).frame()).collect()));
    println!("files: Kotlin {k:?}\n Swift {s:?}\n rule {r:?}");
    assert_eq!(k, r);
    assert_eq!((&s[0][..], &s[1][..], &s[4][..]), (&[1, 0][..], &[1, 0][..], &[1, 0][..]));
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

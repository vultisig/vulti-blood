//! The Blood library against vulti-core's own `list_model`; without the library
//! every test fails.

use std::collections::BTreeMap;
use vb_kit::{Rng, Tally};
use vb_list_model::core::{dress, questions, Arg, List, Words, OPS, Q};
use vb_list_model::model::*;
use vb_list_model::{gen, nasty, vectors, Blood};

fn env(name: &str, d: u64) -> u64 {
    std::env::var(name).map_or(d, |v| v.parse().expect(name))
}

fn seeds() -> Vec<u64> {
    std::env::var("VB_DIFF_SEED").map_or(vec![0xD1FF, 24681357], |s| vec![s.parse().expect("VB_DIFF_SEED")])
}

/// Questions beside the core's answers, counted by function. A mismatch says
/// which function and case, never the input.
struct Run {
    blood: Blood,
    tally: Tally,
    by: BTreeMap<String, [usize; 2]>,
}

impl Run {
    fn new() -> Run {
        Run { blood: Blood::load(), tally: Tally::new(), by: BTreeMap::new() }
    }

    fn check(&mut self, op: &str, list: &[u8], args: &[Arg], want: &[u8]) {
        let got = self.blood.ask(op, list, args);
        let n = self.by.entry(op.into()).or_default();
        n[0] += 1;
        n[1] += (got.bytes() != Some(want)) as usize;
        self.tally.case(op, n[0], Some(want), got.bytes(), self.blood.lib.take_trap().as_ref());
    }

    fn ask(&mut self, v: &[Entry], l: &List, q: &Q) {
        self.check(q.op(), &l.frame, &q.args(v), &q.answer(l));
    }

    fn end(self, title: &str) {
        println!("{title}: {} cases, {} mismatches, {} traps; {:?}", self.tally.cases(), self.tally.mismatches(), self.blood.lib.traps(), self.by);
        self.tally.assert_clean();
        assert_eq!(self.blood.lib.traps(), 0);
    }
}

/// Each vault's cases together, its extras put in.
fn vaults(run: &mut Run, r: &mut Rng, cases: &[Case]) {
    for of_one in cases.chunk_by(|a, b| a.vault_no == b.vault_no) {
        let mut v = of_one[0].vault.as_ref().clone();
        let words = dress(r, &mut v);
        // One index for all of them, as an app holds it: the core answers a
        // search from the one before.
        let l = List::of(&v, &words);
        assert_eq!((l.rows, l.index.len()), (v.len(), v.len()));
        for c in of_one {
            for q in questions(r, &v, &l, &c.ask) {
                run.ask(&v, &l, &q);
            }
        }
    }
}

#[test]
fn vectors_are_the_reference() {
    let kept = std::fs::read(vb_kit::repo_root().join("vectors/list_model.bin")).unwrap();
    let (lists, cases) = vectors::make();
    assert!(kept == vectors::write(&lists, &cases), "stale: run the vectors binary");
    for op in OPS.iter().chain(&["used"]) {
        assert!(cases.iter().filter(|c| c.op == *op).count() >= 40, "few vectors of {op}");
    }
}

#[test]
fn the_vectors() {
    let (lists, cases) = vectors::read(&std::fs::read(vb_kit::repo_root().join("vectors/list_model.bin")).unwrap()).unwrap();
    let mut run = Run::new();
    for c in &cases {
        run.check(&c.op, &lists[c.list], &c.args, &c.answer);
    }
    run.end("the vectors");
}

type Kind = fn(u64, usize) -> Vec<Case>;

/// VB_DIFF_CASES asks of each kind (20,000 unless set), ten a vault; most are
/// several questions.
fn random(what: &str, make: Kind) {
    let n = env("VB_DIFF_CASES", 20_000) as usize;
    for seed in seeds() {
        let mut run = Run::new();
        let mut r = Rng::new(seed ^ 0xC0DE);
        for at in (0..n).step_by(20_000) {
            vaults(&mut run, &mut r, &make(seed.wrapping_add(at as u64), (n - at).min(20_000) / 10));
        }
        run.end(&format!("{what}, seed {seed}"));
    }
}

#[test]
fn random_vaults() {
    random("usual texts", |s, n| gen::cases(s, n, 10, |r, _| r.below(40) as usize).into_iter().map(|c| c.1).collect());
}

#[test]
fn random_vaults_of_texts_people_do_not_type() {
    random("nasty texts", |s, n| nasty::cases(s, n, 10, |r, _| r.below(24) as usize));
}

#[test]
fn sizes_about_every_boundary() {
    let mut run = Run::new();
    let mut r = Rng::new(65);
    for n in (0..=65).chain([127, 128, 129, 255, 256, 257, 5000]) {
        let cases: Vec<Case> = gen::cases(n as u64, 1, 12, |_, _| n).into_iter().map(|c| c.1).collect();
        vaults(&mut run, &mut r, &cases);
    }
    run.end("sizes");
}

fn login(id: String, host: String, username: String, label: String) -> Entry {
    Entry { id, host, username, label, password: "x".into(), ..Entry::default() }
}

fn view(query: &str, sort: usize, pill: usize) -> Q {
    Q::View { query: query.into(), sort, kind: 8, factor: None, pill, used: vec![], only: None }
}

/// Every character in a title, a username, a label, an address, a file's name
/// and a folder, 256 to a vault: what each text rule makes of it.
#[test]
fn every_character() {
    let mut run = Run::new();
    let all: Vec<char> = (0..=0x10FFFF).filter_map(char::from_u32).collect();
    let none = List::of(&[], &Words::new());
    for part in all.chunks(256) {
        let mut v = vec![];
        for (i, c) in part.iter().enumerate() {
            let mut e = login(format!("{c}{i}"), format!("{c}x.{c}y"), format!("{c}{}", i % 3), format!("A{c}Σ{}", ["", "b"][i % 2]));
            e.second = Some((["email", "sms"][i % 2].into(), format!("{c}Σ12{c}3 ")));
            v.push(e);
            let file = File { label: format!("{c}{}", i % 2), name: format!("a.{c}"), folder: format!("{c}/{c}b") };
            v.push(Entry { id: format!("f{i}"), file: Some(file), ..Entry::default() });
        }
        let l = List::of(&v, &Words::new());
        for q in [view("", 0, 0), view("", 3, 1), view("", 4, 1), Q::Factors { only: None }, Q::Folders { extra: vec![] }, Q::FilesFound { query: String::new() }] {
            run.ask(&v, &l, &q);
        }
        let folders = l.index.folders(&[]);
        run.ask(&v, &l, &Q::FoldersInside { folder: String::new(), paths: folders });
        for (i, c) in part.iter().enumerate() {
            for q in [
                Q::TitleLetter { title: format!("{c}m") },
                Q::FileType { name: format!("a.{c}ß") },
                Q::FolderMoved { path: format!("a/{c}/ {c}b{c}"), from: "a".into(), to: format!("{c}x") },
            ] {
                run.ask(&[], &none, &q);
            }
            // A search of it, spaced and in a number.
            if i % 16 == 0 {
                run.ask(&v, &l, &view(&format!("{c}"), 0, 1));
                run.ask(&v, &l, &view(&format!("12{c}3{c}"), 0, 1));
            }
        }
    }
    run.end("every character");
}

/// Folders and files that differ in one character's case, every set of them.
#[test]
fn names_alike_but_for_case() {
    let mut run = Run::new();
    let none = List::of(&[], &Words::new());
    let mut sets: BTreeMap<String, Vec<char>> = BTreeMap::new();
    for c in (0..=0x10FFFF).filter_map(char::from_u32) {
        sets.entry(vulti_core_caseless(c)).or_default().push(c);
    }
    let sets: Vec<Vec<char>> = sets.into_values().filter(|s| s.len() > 1).collect();
    assert!(sets.len() > 1400, "{}", sets.len());
    for s in &sets {
        let paths: Vec<String> = s.iter().rev().flat_map(|c| [format!("a{c}/{c}"), format!("{c}"), format!("x/{c}b")]).collect();
        run.ask(&[], &none, &Q::FoldersInOrder { paths: paths.clone() });
        run.ask(&[], &none, &Q::FoldersInside { folder: "x".into(), paths: paths.clone() });
        run.ask(&[], &none, &Q::FoldersInside { folder: String::new(), paths });
    }
    run.end(&format!("{} sets alike but for case", sets.len()));
}

fn vulti_core_caseless(c: char) -> String {
    vulti_core::list_model::caseless(&c.to_string())
}

/// The Recent record, which the core has no part in: by the rule (rule.rs).
#[test]
fn the_recent_record() {
    let mut run = Run::new();
    for c in gen::cases(9, 20_000, 1, |r, _| r.below(30) as usize).iter().map(|c| &c.1) {
        let mut r = Rng::new(c.vault_no as u64);
        let mut ask = c.ask.clone();
        while !matches!(ask, Ask::Used { .. }) {
            ask = gen::ask(&mut r, &c.vault, gen::Script::Hard);
        }
        let (args, want) = vectors::used(&Case { ask, ..c.clone() });
        run.check("used", &[], &args, &want);
    }
    run.end("the Recent record");
}

/// Frames cut short, lengthened, damaged, and numbers out of their range:
/// VB_NONE or a result, no trap.
#[test]
fn frames_that_do_not_read() {
    let run = Run::new();
    let mut r = Rng::new(4);
    let (mut none, mut some) = (0, 0);
    let (lists, cases) = vectors::make();
    for (k, c) in cases.iter().enumerate().filter(|(_, c)| lists[c.list].len() < 20_000) {
        for at in 0..c.args.len() {
            let whole = match &c.args[at] {
                Arg::List => &lists[c.list],
                Arg::Bytes(b) => b,
                Arg::Number(_) => continue,
            };
            for how in 0..4 {
                let mut bad = whole.clone();
                match how {
                    0 => bad.truncate(r.below(bad.len() as u64 + 1) as usize),
                    1 => bad.push(0),
                    2 if !bad.is_empty() => {
                        let i = r.below(bad.len() as u64) as usize;
                        bad[i] = r.next_u64() as u8;
                    }
                    _ => r.damage(&mut bad),
                }
                let mut args = c.args.clone();
                args[at] = Arg::Bytes(bad);
                match run.blood.ask(&c.op, &lists[c.list], &args).bytes() {
                    Some(_) => some += 1,
                    None => none += 1,
                }
                assert!(run.blood.lib.take_trap().is_none(), "{} {k}: a trap", c.op);
            }
        }
    }
    println!("damaged frames: {none} refused, {some} answered, {} traps", run.blood.lib.traps());
    assert!(none > 1000 && run.blood.lib.traps() == 0);
}

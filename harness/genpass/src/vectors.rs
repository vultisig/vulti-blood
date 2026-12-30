//! vectors/genpass.tsv: a case a line, four tab-separated fields:
//! operation; its scalars ("words digits special", or an f64's bits in
//! hex); the random bytes in hex ("." for none, "-" where the operation
//! takes none); the result in hex, "-" for VB_NONE.

use crate::{Case, Genpass, Style};
use std::path::PathBuf;

pub fn path() -> PathBuf {
    vb_kit::repo_root().join("vectors/genpass.tsv")
}

fn hex(b: &[u8]) -> String {
    b.iter().map(|x| format!("{x:02x}")).collect()
}

fn unhex(s: &str) -> Vec<u8> {
    assert!(s.len() % 2 == 0, "odd hex");
    (0..s.len()).step_by(2).map(|i| u8::from_str_radix(&s[i..i + 2], 16).expect("hex")).collect()
}

/// The file's text: `cases` answered by `u`.
pub fn write(cases: &[Case], u: &dyn Genpass) -> String {
    let mut t = String::new();
    for c in cases {
        let style = |s: &Style| format!("{} {} {}", s.words, s.digits, s.special);
        let (args, random) = match c {
            Case::Generate { style: s, random } if random.is_empty() => (style(s), ".".into()),
            Case::Generate { style: s, random } => (style(s), hex(random)),
            Case::Bits(s) | Case::CrackTimes(s) | Case::Strength(s) => (style(s), "-".into()),
            Case::Duration(b) => (format!("{b:016x}"), "-".into()),
        };
        let out = u.run(c).map_or("-".into(), |o| hex(&o));
        t.push_str(&format!("{}\t{args}\t{random}\t{out}\n", c.op()));
    }
    t
}

pub fn read() -> Vec<(Case, Option<Vec<u8>>)> {
    let text = std::fs::read_to_string(path()).expect("vectors/genpass.tsv is there");
    text.lines().map(line).collect()
}

fn line(l: &str) -> (Case, Option<Vec<u8>>) {
    let f: Vec<&str> = l.split('\t').collect();
    let [op, args, random, out] = f[..] else { panic!("not four fields: {l}") };
    let style = || {
        let n: Vec<u64> = args.split(' ').map(|x| x.parse().expect("a number")).collect();
        Style { words: n[0], digits: n[1], special: n[2] }
    };
    let c = match op {
        "generate_password" => Case::Generate { style: style(), random: if random == "." { vec![] } else { unhex(random) } },
        "password_bits" => Case::Bits(style()),
        "crack_times" => Case::CrackTimes(style()),
        "strength_line" => Case::Strength(style()),
        "human_duration" => Case::Duration(u64::from_str_radix(args, 16).expect("bits")),
        _ => panic!("no operation {op}"),
    };
    (c, (out != "-").then(|| unhex(out)))
}

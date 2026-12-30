//! The Blood Public Suffix List behind seam/psl.h, and the names to ask it.

use vb_kit::{Lib, Rng};

type DomainFn = unsafe extern "C" fn(*const u8, usize, *mut u8, usize) -> i32;

/// The rules, from the Blood source: that they are the crate's is what the tests say.
pub fn rules() -> Vec<String> {
    let text = std::fs::read_to_string(vb_kit::repo_root().join("blood/psl/list.blood")).unwrap();
    let from = text.find("\"\\n").expect("the rules") + 3;
    text[from..text.rfind("\\n\"").unwrap()].split("\\n").map(String::from).collect()
}

pub struct Blood(Lib, DomainFn);

impl Blood {
    pub fn load() -> Blood {
        let lib = Lib::load_or_skip("psl").expect("the Blood library");
        let f = unsafe { lib.sym("vb_psl_domain") }.unwrap();
        Blood(lib, f)
    }

    /// The answer; a trap is a panic.
    pub fn domain(&self, name: &str) -> Option<String> {
        let out = self.0.call(|o, n| unsafe { (self.1)(name.as_ptr(), name.len(), o, n) });
        if let Some(t) = self.0.take_trap() { panic!("{t} on {name}") }
        out.bytes().map(|b| String::from_utf8(b.to_vec()).unwrap())
    }
}

/// What a rule can be asked about: itself, with labels in front, without its first.
pub fn names_of(rule: &str) -> Vec<String> {
    let plain = rule.trim_start_matches(['!', '~']);
    let mut v = Vec::new();
    for base in [plain.replace("*", "x"), plain.replace("*.", ""), plain.replace("*", "www"), plain.replace("*", "city")] {
        for front in ["", "a.", "b.a.", "c-1.b.a.", "www.", "x"] { v.push(format!("{front}{base}")); }
        if let Some((_, rest)) = base.split_once('.') { v.push(rest.into()); }
        v.push(format!("{base}x"));
        v.push(format!("{base}.zz"));
    }
    v
}

pub fn random(r: &mut Rng, labels: &[String], rules: &[String]) -> String {
    let n = r.below(5) as usize;
    let mut v: Vec<String> = (0..n).map(|_| match r.below(4) {
        0 => (0..1 + r.below(8)).map(|_| *r.pick(b"abcz019-") as char).collect(),
        _ => labels[r.below(labels.len() as u64) as usize].clone(),
    }).collect();
    if n == 0 || r.chance(2, 3) {
        let rule = &rules[r.below(rules.len() as u64) as usize];
        v.push(rule.trim_start_matches(['!', '~']).replace('*', "q"));
    }
    v.join(".")
}

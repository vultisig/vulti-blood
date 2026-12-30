//! Reads NIST's ACVP vector files for the tests acvp.rs of harness/mlkem and
//! harness/mldsa (`#[path]`), with a JSON reader of its own so that neither
//! harness gains a crate. The files come from fetch.sh, which checks their
//! SHA-256; ACVP_DIR names another folder (altered copies, to show that the
//! tests can fail).
//!
//! The vectors are public. Even so a failure is named by file, group, case
//! and field, not by bytes.
#![allow(dead_code)]

use std::collections::BTreeMap;

#[derive(Debug)]
pub enum Json {
    Null,
    Bool(bool),
    Int(i64),
    Str(String),
    List(Vec<Json>),
    Map(BTreeMap<String, Json>),
}

impl Json {
    pub fn get(&self, k: &str) -> Option<&Json> {
        match self {
            Json::Map(m) => m.get(k),
            _ => panic!("not an object, looking for {k}"),
        }
    }
    pub fn at(&self, k: &str) -> &Json {
        self.get(k).unwrap_or_else(|| panic!("no field {k}"))
    }
    pub fn str(&self, k: &str) -> &str {
        match self.at(k) {
            Json::Str(s) => s,
            _ => panic!("{k} is not a string"),
        }
    }
    pub fn int(&self, k: &str) -> i64 {
        match self.at(k) {
            Json::Int(n) => *n,
            _ => panic!("{k} is not a number"),
        }
    }
    pub fn bool(&self, k: &str) -> bool {
        match self.at(k) {
            Json::Bool(b) => *b,
            _ => panic!("{k} is not true or false"),
        }
    }
    pub fn list(&self, k: &str) -> &[Json] {
        match self.at(k) {
            Json::List(v) => v,
            _ => panic!("{k} is not a list"),
        }
    }
    /// A hex field as bytes.
    pub fn hex(&self, k: &str) -> Vec<u8> {
        let s = self.str(k);
        assert!(s.len() % 2 == 0, "{k}: odd hex");
        (0..s.len() / 2).map(|i| u8::from_str_radix(&s[2 * i..2 * i + 2], 16).expect("hex")).collect()
    }
    /// A hex field of exactly N bytes.
    pub fn arr<const N: usize>(&self, k: &str) -> [u8; N] {
        let v = self.hex(k);
        assert!(v.len() == N, "{k}: {} bytes, not {N}", v.len());
        v.try_into().unwrap()
    }
}

struct Reader<'a> {
    b: &'a [u8],
    i: usize,
}

impl Reader<'_> {
    fn space(&mut self) {
        while self.i < self.b.len() && matches!(self.b[self.i], b' ' | b'\t' | b'\r' | b'\n') {
            self.i += 1;
        }
    }
    fn peek(&mut self) -> u8 {
        self.space();
        *self.b.get(self.i).expect("JSON ends early")
    }
    fn take(&mut self, c: u8) {
        assert!(self.peek() == c, "JSON at {}: expected {:?}", self.i, c as char);
        self.i += 1;
    }
    fn word(&mut self, w: &str) {
        assert!(self.b[self.i..].starts_with(w.as_bytes()), "JSON at {}: expected {w}", self.i);
        self.i += w.len();
    }
    /// No escapes: these files have none in what is read; one would stop here.
    fn string(&mut self) -> String {
        self.take(b'"');
        let from = self.i;
        while self.b[self.i] != b'"' {
            assert!(self.b[self.i] != b'\\', "JSON at {}: escapes are not read", self.i);
            self.i += 1;
        }
        self.i += 1;
        String::from_utf8(self.b[from..self.i - 1].to_vec()).expect("UTF-8")
    }
    fn value(&mut self) -> Json {
        match self.peek() {
            b'{' => {
                self.i += 1;
                let mut m = BTreeMap::new();
                while self.peek() != b'}' {
                    if !m.is_empty() {
                        self.take(b',');
                        self.space();
                    }
                    let k = self.string();
                    self.take(b':');
                    let v = self.value();
                    assert!(m.insert(k, v).is_none(), "JSON at {}: a key twice", self.i);
                }
                self.i += 1;
                Json::Map(m)
            }
            b'[' => {
                self.i += 1;
                let mut v = Vec::new();
                while self.peek() != b']' {
                    if !v.is_empty() {
                        self.take(b',');
                    }
                    v.push(self.value());
                }
                self.i += 1;
                Json::List(v)
            }
            b'"' => Json::Str(self.string()),
            b't' => {
                self.word("true");
                Json::Bool(true)
            }
            b'f' => {
                self.word("false");
                Json::Bool(false)
            }
            b'n' => {
                self.word("null");
                Json::Null
            }
            _ => {
                let from = self.i;
                while self.i < self.b.len() && matches!(self.b[self.i], b'-' | b'0'..=b'9') {
                    self.i += 1;
                }
                let s = std::str::from_utf8(&self.b[from..self.i]).unwrap();
                Json::Int(s.parse().unwrap_or_else(|_| panic!("JSON at {from}: not a whole number")))
            }
        }
    }
}

pub fn parse(text: &[u8]) -> Json {
    let mut r = Reader { b: text, i: 0 };
    let v = r.value();
    r.space();
    assert!(r.i == text.len(), "JSON: more after the value");
    v
}

/// One test group: what is asked and what NIST expects, case by case.
pub struct Group {
    pub file: &'static str,
    pub ask: Json,
    pub cases: Vec<(Json, Json)>,
}

/// The groups of one vector set for one parameter set.
pub fn groups(file: &'static str, parameter_set: &str) -> Vec<Group> {
    let dir = std::env::var("ACVP_DIR")
        .unwrap_or_else(|_| format!("{}/../target/acvp", env!("CARGO_MANIFEST_DIR")));
    let read = |name: &str| {
        let path = format!("{dir}/{file}/{name}.json");
        let text = std::fs::read(&path).unwrap_or_else(|e| panic!("{path}: {e}. Run vectors/acvp/fetch.sh"));
        match parse(&text) {
            Json::Map(mut m) => match m.remove("testGroups") {
                Some(Json::List(v)) => v,
                _ => panic!("{path}: no testGroups"),
            },
            _ => panic!("{path}: not an object"),
        }
    };
    let (asked, expected) = (read("prompt"), read("expectedResults"));
    assert_eq!(asked.len(), expected.len(), "{file}: groups");
    let mut out = Vec::new();
    for (mut ask, mut want) in asked.into_iter().zip(expected) {
        assert_eq!(ask.int("tgId"), want.int("tgId"), "{file}: group order");
        if ask.str("parameterSet") != parameter_set {
            continue;
        }
        let tests = |g: &mut Json| match g {
            Json::Map(m) => match m.remove("tests") {
                Some(Json::List(v)) => v,
                _ => panic!("{file}: no tests"),
            },
            _ => unreachable!(),
        };
        let (a, w) = (tests(&mut ask), tests(&mut want));
        assert_eq!(a.len(), w.len(), "{file}: cases");
        let cases: Vec<_> = a.into_iter().zip(w).collect();
        for (a, w) in &cases {
            assert_eq!(a.int("tcId"), w.int("tcId"), "{file}: case order");
        }
        out.push(Group { file, ask, cases });
    }
    out
}

/// What one side did with one group.
#[derive(Default)]
pub struct Side {
    pub name: &'static str,
    pub cases: usize,
    pub passed: usize,
    pub comparisons: usize,
    pub failed: Vec<String>,
}

impl Side {
    pub fn new(name: &'static str) -> Self {
        Side { name, ..Default::default() }
    }
    /// One case: every named answer has to be the expected one.
    pub fn case(&mut self, tc: i64, answers: &[(&str, bool)]) {
        self.cases += 1;
        self.comparisons += answers.len();
        let bad: Vec<_> = answers.iter().filter(|a| !a.1).map(|a| a.0).collect();
        if bad.is_empty() {
            self.passed += 1;
        } else {
            self.failed.push(format!("tcId {tc}: {}", bad.join(", ")));
        }
    }
}

/// The table of a test, and its verdict at the end, so that a failure does
/// not hide the groups after it.
#[derive(Default)]
pub struct Table {
    /// name, cases, passed, comparisons
    pub totals: Vec<(&'static str, usize, usize, usize)>,
    pub failures: Vec<String>,
    pub not_applicable: usize,
}

impl Table {
    pub fn ran(&mut self, g: &Group, what: &str, sides: Vec<Side>) {
        for s in sides {
            println!(
                "{} tg {:>2} {what}: {}: {}/{} cases, {} comparisons",
                g.file, g.ask.int("tgId"), s.name, s.passed, s.cases, s.comparisons
            );
            for f in &s.failed {
                self.failures.push(format!("{} {} tg {} {f}", s.name, g.file, g.ask.int("tgId")));
            }
            match self.totals.iter_mut().find(|t| t.0 == s.name) {
                Some(t) => {
                    t.1 += s.cases;
                    t.2 += s.passed;
                    t.3 += s.comparisons;
                }
                None => self.totals.push((s.name, s.cases, s.passed, s.comparisons)),
            }
        }
    }
    pub fn skipped(&mut self, g: &Group, what: &str, why: &str) {
        println!("{} tg {:>2} {what}: NOT RUN, {} cases: {why}", g.file, g.ask.int("tgId"), g.cases.len());
        self.not_applicable += g.cases.len();
    }
    /// `cases`: how many each side has to have run, so that nothing passes
    /// by being absent.
    pub fn finish(self, cases: &[(&str, usize)], not_applicable: usize) {
        for (name, n, passed, comparisons) in &self.totals {
            println!("TOTAL {name}: {passed}/{n} cases, {comparisons} comparisons");
        }
        println!("TOTAL not run: {} cases", self.not_applicable);
        for f in &self.failures {
            println!("FAILED {f}");
        }
        let ran: Vec<_> = self.totals.iter().map(|t| (t.0, t.1)).collect();
        assert_eq!(ran, cases, "cases run");
        assert_eq!(self.not_applicable, not_applicable, "cases not run");
        assert!(self.failures.is_empty(), "{} failed cases", self.failures.len());
    }
}

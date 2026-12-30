//! Every function of sites.rs, Blood against Rust. VS_CASES (default 300,000)
//! texts, each through all 18; VS_SEED (default 1).

use vb_kit::Rng;
use vs_siterules::{blood, rust, same_file, text, Said, OPS};

fn env(name: &str, default: u64) -> u64 {
    std::env::var(name).map_or(default, |v| v.parse().unwrap())
}

#[derive(Default)]
struct Tally {
    compared: [u64; 19],
    given: [u64; 19],
    differ: [u64; 19],
}

impl Tally {
    fn all(&mut self, s: &str) {
        for op in 1..OPS.len() {
            self.one(op, s);
        }
    }
    fn one(&mut self, op: usize, s: &str) {
        let (b, r) = (blood(op, s), rust(op, s));
        self.compared[op] += 1;
        self.given[op] += (r != Said::None) as u64;
        if b != r {
            self.differ[op] += 1;
            if self.differ[op] <= 2 {
                println!("DIFFERS {}({s:?})\n  blood {b:?}\n  rust  {r:?}", OPS[op]);
            }
        }
    }
    fn finish(&self, what: &str) {
        for op in 1..OPS.len() {
            if self.compared[op] > 0 {
                println!("{what}, {}: compared={} answered={} mismatches={}", OPS[op], self.compared[op], self.given[op], self.differ[op]);
            }
        }
        println!("{what}: compared={} mismatches={}", self.compared.iter().sum::<u64>(), self.differ.iter().sum::<u64>());
        assert_eq!(self.differ.iter().sum::<u64>(), 0, "{what}");
    }
}

#[test]
fn random_texts() {
    let (n, seed) = (env("VS_CASES", 300_000), env("VS_SEED", 1));
    let mut r = Rng::new(seed);
    let mut t = Tally::default();
    for _ in 0..n {
        let s = text(&mut r);
        t.all(&s);
        assert!(same_file(&s), "the private functions are not of the core's file");
    }
    t.finish("random");
}

/// By hand: the examples of the file's own comments and what is at an edge.
#[test]
fn by_hand() {
    let mut t = Tally::default();
    let long = "a.".repeat(126) + "a";
    for s in [
        "", " ", ".", "..", "www.", "www..", "www.com", "www.gov.uk", "www.bank.co.uk", "WWW.Bank.com", "www.acme.okta.com", "acme.okta.com",
        "okta.com", "www.okta.com", "bank.com", "bank.com.", "bank.com..", "login.bank.co.uk", "localhost", "163", "10.0.0.01", "127.1",
        "0x7f.0.0.1", "0x", "a.0x", "256.1.1.1", "nas.01", "1.2.3.4.5", "[::1]", "[::1]:80", "[::1]:x", "::1", "::1]", "[", "[]", "[]:", "]:", ":", "::", "a:",
        "a:80", "a:80a", "a:80:90", "://", "x://", "://x", "a/://b", "https://", "https://me@www.Bank.com:443/login", "bank.com/?next=https://evil.com",
        "evil.com\\@bank.com", "a@b@c.com", "@", "a@", "@\u{a0}bank.com\u{a0}:80", "https:// bank.com /x", "\u{200b}bank.com\u{feff}", "ΣΑΣ.gr", "İ.com",
        "github", "Tax Return", "ΟΔΟΣ", "ΟΔΟΣ x", "see https://bank.com/x now", "HTTPS://a.com http://b.com", "https:// http://b.com", "http://\u{e9}", "http:/",
        "beta.foreflight.com", "...a.b", "1.2.", "a:b", "é.é", &long, &(long.clone() + "b"), &(long.clone() + "."), &(long.clone() + ".."),
    ] {
        t.all(s);
    }
    t.finish("by hand");
}

/// Every character there is, alone, in a host, around one and in a word.
#[test]
fn every_character() {
    let mut t = Tally::default();
    for c in (0..=0x10FFFF).filter_map(char::from_u32) {
        for s in [c.to_string(), format!("{c}bank.com{c}"), format!("a{c}Σ")] {
            for op in [7, 8, 9, 10, 17] {
                t.one(op, &s);
            }
        }
        if (c as u32) < 0x3000 {
            for s in [format!("https://me{c}bank.com"), format!("bank.com:{c}80"), format!("x http{c}://bank.com http://bank{c}.com"), format!("1{c}2.3")] {
                t.all(&s);
            }
        }
    }
    t.finish("characters");
}

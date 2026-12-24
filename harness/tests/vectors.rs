//! The vectors file against both ends of the seam: the Rust reference
//! called directly, and through the C symbols; and against the Blood
//! library, when it is built. A failure after the pin
//! moved means the reference changed: regenerate the file
//! (`cargo run --release --bin vectors`) and review its diff.

use serde_json::Value;
use vb_harness::blood::{BloodSeam, Tally};
use vb_harness::gen;
use vb_harness::seam_c::CSeam;
use vb_harness::usage::{RustRef, Usage};

fn cases() -> Vec<(usize, String, Value, Option<String>)> {
    let path = concat!(env!("CARGO_MANIFEST_DIR"), "/../vectors/usage.jsonl");
    let text = std::fs::read_to_string(path).expect("vectors/usage.jsonl is there");
    text.lines()
        .enumerate()
        .map(|(i, line)| {
            let n = i + 1;
            let v: Value = serde_json::from_str(line).unwrap_or_else(|e| panic!("case {n}: {e}"));
            let op = v["op"].as_str().unwrap_or_else(|| panic!("case {n}: no op")).to_string();
            let out = match &v["out"] {
                Value::Null => None,
                Value::String(s) => Some(s.clone()),
                _ => panic!("case {n}: out is neither text nor null"),
            };
            (n, op, v["args"].clone(), out)
        })
        .collect()
}

fn check(name: &str, u: &dyn Usage) {
    let cases = cases();
    assert!(cases.len() >= 250, "only {} cases", cases.len());
    for (n, op, args, want) in cases {
        let got = gen::run(u, &op, &args).unwrap_or_else(|e| panic!("case {n}: {e}"));
        assert!(
            got == want,
            "{name}: case {n} ({op}) differs\n  args: {}\n  want: {want:?}\n  got:  {got:?}",
            short(&args.to_string())
        );
    }
}

fn short(s: &str) -> String {
    if s.len() <= 600 {
        return s.to_string();
    }
    let mut end = 600;
    while !s.is_char_boundary(end) {
        end -= 1;
    }
    format!("{}... ({} bytes)", &s[..end], s.len())
}

#[test]
fn rust_reference_reproduces_the_vectors() {
    check("RustRef", &RustRef);
}

#[test]
fn c_seam_reproduces_the_vectors() {
    check("CSeam", &CSeam);
}

/// The file is what the generator writes now: a changed generator, or a
/// changed reference, shows here and not only in a stale file.
#[test]
fn the_file_is_the_generators() {
    let made = gen::cases();
    let read = cases();
    assert_eq!(made.len(), read.len(), "the file has another number of cases");
    for (c, (n, op, args, _)) in made.iter().zip(read) {
        assert!(c.op == op && c.args == args, "case {n}: the generator makes another case");
    }
}

/// Every output is canonical: it parses, and writing it again gives the
/// same bytes (no whitespace, keys in order).
#[test]
fn outputs_are_canonical() {
    for (n, _, _, out) in cases() {
        if let Some(s) = out {
            let v: Value = serde_json::from_str(&s).unwrap_or_else(|e| panic!("case {n}: {e}"));
            assert!(v.to_string() == s, "case {n}: not canonical");
        }
    }
}

/// The Blood library gives every golden answer, byte for byte, and traps
/// on none. Every mismatch is counted per operation and the first three
/// are shown. Skipped when the library is not built, unless
/// `VB_REQUIRE_BLOOD=1`.
#[test]
fn blood_reproduces_the_vectors() {
    let Some(blood) = BloodSeam::load_or_skip() else {
        return;
    };
    let mut tally = Tally::default();
    for (n, op, args, want) in cases() {
        let got = gen::run(&blood, &op, &args).unwrap_or_else(|e| panic!("case {n}: {e}"));
        tally.case(&format!("case {n}"), &op, &want, &got, blood.take_trap());
    }
    println!(
        "Blood library {} against vectors/usage.jsonl ({}):\n{}",
        blood.lib_path().display(),
        if blood.reports_traps() {
            "traps are checked after every call"
        } else {
            "the library has no blood_last_trap_code: a trap would pass as an empty result"
        },
        tally.report()
    );
    assert!(
        tally.mismatches() == 0,
        "Blood: {} of {} vectors differ\n{}",
        tally.mismatches(),
        tally.cases(),
        tally.report()
    );
}

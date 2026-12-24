//! The vectors file against both ends of the seam: the Rust reference
//! called directly, and through the C symbols; and against the Blood
//! library, when it is built. A failure after the pin
//! moved means the reference changed: regenerate the file
//! (`cargo run --release --bin vectors`) and review its diff.

use serde_json::Value;
use vb_harness::blood::{BloodSeam, Tally};
use vb_harness::gen::{self, Case};
use vb_harness::seam_c::CSeam;
use vb_harness::usage::{frame, RustRef, Usage};

/// (case number, the case, its golden answer).
fn cases() -> Vec<(usize, Case, Option<Vec<u8>>)> {
    let path = concat!(env!("CARGO_MANIFEST_DIR"), "/../vectors/usage.jsonl");
    let text = std::fs::read_to_string(path).expect("vectors/usage.jsonl is there");
    text.lines()
        .enumerate()
        .map(|(i, line)| {
            let n = i + 1;
            let v: Value = serde_json::from_str(line).unwrap_or_else(|e| panic!("case {n}: {e}"));
            let bytes = |k: &str| {
                v[k].as_str()
                    .and_then(gen::unhex)
                    .unwrap_or_else(|| panic!("case {n}: \"{k}\" is not hex"))
            };
            let op = match v["op"].as_str() {
                Some("add") => "add",
                Some("entry") => "entry",
                Some("summary") => "summary",
                _ => panic!("case {n}: no known op"),
            };
            let now = v["now"].as_u64().unwrap_or_else(|| panic!("case {n}: no now"));
            let out = match &v["out"] {
                Value::Null => None,
                Value::String(_) => Some(bytes("out")),
                _ => panic!("case {n}: out is neither hex nor null"),
            };
            (n, Case { op, a: bytes("a"), b: bytes("b"), now }, out)
        })
        .collect()
}

fn check(name: &str, u: &dyn Usage) {
    let cases = cases();
    assert!(cases.len() >= 343, "only {} cases", cases.len());
    for (n, c, want) in cases {
        let got = c.run(u);
        assert!(
            got == want,
            "{name}: case {n} ({}) differs\n  a: {}\n  b: {}\n  now: {}\n  want: {}\n  got:  {}",
            c.op,
            short(&c.a),
            short(&c.b),
            c.now,
            want.as_deref().map(short).unwrap_or("none".into()),
            got.as_deref().map(short).unwrap_or("none".into()),
        );
    }
}

fn short(b: &[u8]) -> String {
    let cut = &b[..b.len().min(300)];
    let shown = match std::str::from_utf8(cut) {
        Ok(t) if !t.chars().any(|c| c.is_control()) => t.to_string(),
        _ => gen::hex(cut),
    };
    if b.len() > 300 {
        format!("{shown}... ({} bytes)", b.len())
    } else {
        shown
    }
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
    for (c, (n, r, _)) in made.iter().zip(read) {
        assert!(*c == r, "case {n}: the generator makes another case");
    }
}

/// Every output is what the header says: `add`'s is notes in the form
/// the reference writes (parsing and writing them again gives the same
/// bytes), the others are whole frames, and none is empty.
#[test]
fn outputs_are_well_formed() {
    for (n, c, out) in cases() {
        let Some(out) = out else { continue };
        assert!(!out.is_empty(), "case {n}: an empty result");
        match c.op {
            "add" => {
                let s = std::str::from_utf8(&out).unwrap_or_else(|e| panic!("case {n}: {e}"));
                let v: Value = serde_json::from_str(s).unwrap_or_else(|e| panic!("case {n}: {e}"));
                assert!(v.to_string() == s, "case {n}: not canonical");
            }
            "entry" => {
                let e = frame::EntryOut::read(&out).unwrap_or_else(|| panic!("case {n}: not a frame"));
                assert!(e.write() == out && e.months.len() == 12, "case {n}");
            }
            _ => {
                let s = frame::SummaryOut::read(&out).unwrap_or_else(|| panic!("case {n}: not a frame"));
                assert!(s.write() == out, "case {n}");
                assert!(s.entries.windows(2).all(|w| w[0].0 < w[1].0), "case {n}: ids out of order");
            }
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
    for (n, c, want) in cases() {
        let got = c.run(&blood);
        tally.case(&format!("case {n}"), c.op, &want, &got, blood.take_trap());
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

//! The vectors file: the generator makes it again byte for byte, the
//! reference through its C symbols reproduces it, and the Blood library.
//! One function for the two tests that read the file.

use vb_kit::Out;
use vb_picture_key::api::{Blood, Case, Direct, Fns, RustC, Seam, OPS};
use vb_picture_key::compare::{either_zero, Tally};
use vb_picture_key::{gen, vectors};

/// Hiding with its checks takes minutes a case: the ten lines of these two operations are 87% of the file's 29 minutes on 4 cores, on the
/// reference's side as on Blood's, optimised or not (reports/speed-of-work).
const SLOW: [&str; 2] = ["hide", "embed_checked"];

/// Every line but those of SLOW, on every side.
#[test]
fn every_side_reproduces_the_vectors() {
    sides(false);
}

/// The lines of SLOW, checked the same way. Not in a plain `cargo test`: `scripts/check.sh --slow`, or
/// `cargo test -p vb-picture_key --test vectors -- --ignored`.
#[test]
#[ignore = "25 minutes: scripts/check.sh --slow"]
fn every_side_reproduces_the_slow_vectors() {
    sides(true);
}

/// The lines whose operation is in SLOW (`slow`), or all the others. The two runs together are every line and every operation.
fn sides(slow: bool) {
    let file = std::fs::read_to_string(vectors::path()).expect("vectors/picture_key.txt (bin picture_key-vectors)");
    let lines: Vec<&str> = file.lines().filter(|l| !l.starts_with('#')).collect();
    let cases = gen::vector_cases();
    assert_eq!(lines.len(), cases.len(), "the file is stale");
    let (rust, blood) = (RustC(Fns::reference()), Blood::load_or_skip());
    let (mut wrong, mut t, mut seen) = (Vec::new(), Tally::default(), [(false, false); OPS.len()]);
    let mut ran = 0;
    for ((name, c), line) in cases.iter().zip(&lines) {
        if SLOW.contains(&c.name()) != slow {
            continue;
        }
        ran += 1;
        let want = Direct.run(c);
        // Hiding takes seconds; tests/seam.rs calls it through C.
        let through = if slow { want.clone() } else { rust.run(c) };
        assert!(through == want, "{name}: the reference through C is another");
        for (who, out) in [("direct", &want), ("through C", &through)] {
            if format!("{} {}", vectors::input(name, c), vectors::answer(out)) != **line {
                wrong.push(format!("{name} ({who})"));
            }
        }
        match want {
            Out::None => seen[c.op].1 = true,
            _ => seen[c.op].0 = true,
        }
        if let Some(b) = &blood {
            t.case(c.name(), name, want.bytes(), &either_zero(c, &want, b.run(c)), b.lib.take_trap());
        }
    }
    // The file is of the Mac's libm, and so are the inputs attack.rs made.
    if cfg!(target_os = "macos") {
        assert!(wrong.is_empty(), "the reference does not reproduce: {wrong:?}");
    } else {
        println!("{} lines of the file are not this system's reference's", wrong.len() / 2);
    }
    println!("Blood against {ran} of {} vectors:\n{}", lines.len(), t.report());
    t.assert_clean();
    for (i, (op, _)) in OPS.iter().enumerate() {
        if SLOW.contains(op) != slow {
            continue;
        }
        assert!(seen[i].0, "{op} has no result");
        assert!(seen[i].1 || *op == "constants", "{op} has no refusal");
    }
}

/// Every strength step, scramble and picture kind above goes in; this is
/// that what tests.rs reads is read, and what it does not is not.
#[test]
fn the_fixed_reads_are_of_both_kinds() {
    let (mut read, mut not) = (0, 0);
    for (name, c) in gen::vector_cases() {
        let one: &Case = &c;
        if c.name() == "read_gray" && !name.starts_with("refused") {
            match Direct.run(one).bytes().map(<[u8]>::len) {
                Some(28) => read += 1,
                Some(4) => not += 1,
                _ => panic!("{name}"),
            }
        }
    }
    println!("{read} fixed pictures read, {not} do not");
    assert!(read >= 20 && not >= 10);
}

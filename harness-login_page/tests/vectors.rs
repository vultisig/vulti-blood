//! vectors/login_page.tsv against the Rust reference, called directly and
//! through its C exports, and against the Blood library when it is built.

use vb_kit::Tally;
use vb_login_page::{gen, reference, vectors, BloodSeam, CSeam, LoginPage, RustRef};

fn check(u: &dyn LoginPage) {
    let mut tally = Tally::new();
    for (i, (c, want)) in vectors::read().iter().enumerate() {
        tally.case(c.op, i + 1, want.as_deref(), gen::run(u, c).as_deref(), None);
    }
    assert!(tally.cases() >= 500);
    tally.assert_clean();
}

#[test]
fn rust_reference_reproduces_the_vectors() {
    check(&RustRef);
}

#[test]
fn c_seam_reproduces_the_vectors() {
    check(&CSeam);
}

#[test]
fn the_file_is_the_generators() {
    let read: Vec<gen::Case> = vectors::read().into_iter().map(|c| c.0).collect();
    assert!(read == gen::cases(), "run `cargo run --release -p vb-login-page --bin vectors`");
}

/// The copy in src/reference answers as vulti-core's own public functions.
#[test]
fn the_copied_reference_is_vultis() {
    for c in gen::cases().into_iter().chain(gen::random_cases(7, 5_000)) {
        let (Ok(a), Ok(b)) = (std::str::from_utf8(&c.args[0]), std::str::from_utf8(&c.args[1])) else {
            continue;
        };
        assert_eq!(
            reference::login_page::normalize_login_url(a, b),
            vulti_core::login_page::normalize_login_url(a, b)
        );
        assert_eq!(
            reference::login_page::open_url(a, Some(b)),
            vulti_core::login_page::open_url(a, Some(b))
        );
    }
}

#[test]
fn blood_reproduces_the_vectors() {
    let Some(blood) = BloodSeam::load_or_skip() else {
        return;
    };
    let mut tally = Tally::new();
    for (i, (c, want)) in vectors::read().iter().enumerate() {
        let got = gen::run(&blood, c);
        tally.case(c.op, i + 1, want.as_deref(), got.as_deref(), blood.lib.take_trap().as_ref());
    }
    println!("Blood against vectors/login_page.tsv, {} cases, {} traps:\n{}", tally.cases(), blood.lib.traps(), tally.report());
    tally.assert_clean();
}

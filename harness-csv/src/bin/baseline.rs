//! Times an export of 5,000 everyday logins, both sides through the C seam.

use vb_csv::{blood::Blood, gen, seam_c, seam_c::CSeam, Csv};
use vb_kit::{fmt_ms, time, Timing};

const RUNS: usize = 60;

fn main() {
    if vb_kit::debug_build() {
        println!("WARNING: a debug build; these timings mean nothing");
    }
    let input = gen::everyday(5000);
    let want = CSeam.logins_csv(&input).0.unwrap();
    println!(
        "5,000 logins: {} bytes in, {} bytes out, {RUNS} runs",
        input.len(),
        want.len()
    );
    let mut out = vec![0u8; want.len()];
    let rust = time(10, RUNS, || {
        let n = unsafe {
            seam_c::vb_csv_logins_csv(input.as_ptr(), input.len(), out.as_mut_ptr(), out.len())
        };
        assert_eq!(n as usize, want.len());
    });
    show("Rust", &rust);
    let entries = vb_csv::read_entries(&input).unwrap();
    let alone = time(10, RUNS, || {
        std::hint::black_box(vulti_core::csv::logins_csv(&entries));
    });
    show("  of which logins_csv alone", &alone);
    let Some(b) = Blood::load() else { return };
    assert!(
        b.logins_csv(&input) == (Some(want.clone()), None),
        "Blood's answer differs"
    );
    let blood = time(10, RUNS, || {
        let n = unsafe { (b.ops[0])(input.as_ptr(), input.len(), out.as_mut_ptr(), out.len()) };
        assert_eq!(n as usize, want.len());
    });
    assert!(b.lib.take_trap().is_none());
    show("Blood", &blood);
    println!(
        "Blood / Rust: {:.2} (median), {:.2} (fastest)",
        blood.median_ns as f64 / rust.median_ns as f64,
        blood.fastest_ns as f64 / rust.fastest_ns as f64
    );
}

fn show(name: &str, t: &Timing) {
    println!(
        "{name}: median {}, fastest {}",
        fmt_ms(t.median_ns),
        fmt_ms(t.fastest_ns)
    );
}

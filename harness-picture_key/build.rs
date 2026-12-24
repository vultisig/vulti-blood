//! Opens the reference for the stage operations of seam/picture_key.h
//! without touching it: src/reference/ is byte for byte Vulti's (a test
//! checks it), and this writes the copy that is compiled into OUT_DIR,
//!
//! * with a module of this crate's under hidden/mod.rs and under
//!   hidden/read.rs (src/probe_hidden.rs, src/probe_read.rs), which sees
//!   their private functions, and
//! * with a line at three places of read.rs that shows the probe what is
//!   there (the autocorrelation and its peaks, the ways round, the soft
//!   bits) and stops when that was all the caller wanted. Outside a stage
//!   operation the lines do nothing;
//! * with par.rs's limit of 8 threads read from this crate's
//!   `reference_threads` (8 unless it is set), to time it on one thread.

use std::path::Path;

/// `text` with `add` after the one place `at` is.
fn after(text: &str, at: &str, add: &str) -> String {
    assert_eq!(text.matches(at).count(), 1, "read.rs has {at:?} other than once");
    text.replace(at, &format!("{at}{add}"))
}

fn main() {
    let krate = std::env::var("CARGO_MANIFEST_DIR").unwrap();
    let out = std::env::var("OUT_DIR").unwrap();
    let from = Path::new(&krate).join("src/reference");
    let to = Path::new(&out).join("picture");
    std::fs::create_dir_all(to.join("hidden")).unwrap();
    println!("cargo:rerun-if-changed=build.rs");
    println!("cargo:rerun-if-changed={}", from.display());
    let probe = |name: &str| format!("\n#[path = {:?}]\npub mod probe;\n", format!("{krate}/src/{name}"));
    let files = [
        "mod.rs", "hidden/mod.rs", "hidden/attack.rs", "hidden/conv.rs", "hidden/embed.rs", "hidden/fft.rs",
        "hidden/gallery.rs", "hidden/image.rs", "hidden/par.rs", "hidden/read.rs", "hidden/tests.rs",
    ];
    for f in files {
        println!("cargo:rerun-if-changed={}", from.join(f).display());
        let mut text = std::fs::read_to_string(from.join(f)).unwrap();
        match f {
            "hidden/mod.rs" => text += &probe("probe_hidden.rs"),
            "hidden/read.rs" => {
                text = after(
                    &text,
                    "    peaks.truncate(16);\n",
                    "    if probe::lags(&hp, rmin, rmax, tau, &peaks) { return vec![]; }\n",
                );
                text = after(
                    &text,
                    "    cands.sort_by(|p, q| q.0.total_cmp(&p.0));\n",
                    "    if probe::ways(cp, &cands) { return None; }\n",
                );
                text = after(
                    &text,
                    "    // Each scramble in turn: its flipped bits change sign back.\n",
                    "    if probe::soft(best.0, &l) { return None; }\n",
                );
                text += &probe("probe_read.rs");
            }
            "hidden/par.rs" => {
                assert_eq!(text.matches(".min(MAX)").count(), 2, "par.rs has .min(MAX) other than twice");
                text = text.replace(".min(MAX)", ".min(crate::reference_threads(MAX))");
            }
            _ => {}
        }
        std::fs::write(to.join(f), text).unwrap();
    }
    std::fs::write(
        Path::new(&out).join("reference.rs"),
        format!("#[allow(dead_code, unused_imports)]\n#[path = {:?}]\npub mod picture;\n", to.join("mod.rs")),
    )
    .unwrap();
}

//! Times an import of 5,000 everyday logins into a vault of 500:
//! `cargo run --release -p vb-password-import --bin baseline`. The core's
//! `plan_file`, and Blood through its seam: framing the vault, read, ask, the
//! core's answers, plan, and the entries read back.

use vb_kit::time;
use vb_password_import::blood::{vault, Blood};
use vb_password_import::{gen, rust, Case};

const WARM: usize = 40;
const RUNS: usize = 41;

fn main() {
    if vb_kit::debug_build() {
        println!("WARNING: a debug build; these timings mean nothing");
    }
    let data = gen::everyday(5000);
    let existing = (0..500).map(|i| gen::login(&format!("old{i}.example"), &format!("user{i}"), &format!("pw{i}"))).collect();
    let c = Case { name: "everyday".into(), data, existing, later: vec![] };
    let blood = Blood::load().unwrap();
    assert!(blood.run(&c, 1).unwrap() == rust::file(&c, 1), "the answers differ");
    let ms = |n: u64| format!("{:.2} ms", n as f64 / 1e6);
    println!("| | median | fastest |\n|---|---:|---:|");
    let t = time(WARM, RUNS, || {
        std::hint::black_box(rust::file(&c, 1));
    });
    println!("| Rust, with the harness's framing | {} | {} |", ms(t.median_ns), ms(t.fastest_ns));
    let t = time(WARM, RUNS, || {
        std::hint::black_box(blood.import(&c.data, &vault(&c.existing), 1).unwrap().ok().unwrap());
    });
    println!("| Blood, the whole import | {} | {} |", ms(t.median_ns), ms(t.fastest_ns));
    println!("\nTraps in the timed calls: {}", blood.lib.traps());
}

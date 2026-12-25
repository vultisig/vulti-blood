//! Times an import of 5,000 everyday logins into a vault of 500:
//! `cargo run --release -p vb-password-import --bin baseline`. Kotlin and
//! Swift time `PasswordImport.plan` inside their runners after a warm-up;
//! Blood is timed here, through its seam: framing the vault, read, ask, the
//! core's answers, plan, and the entries read back. The ids each new entry
//! gets are in the first two and not in Blood's, so they are timed apart.

use vb_kit::time;
use vb_password_import::blood::{vault, Blood};
use vb_password_import::{gen, Answer, Case, Reference};

const WARM: usize = 40;
const RUNS: usize = 41;

fn main() {
    if vb_kit::debug_build() {
        println!("WARNING: a debug build; these timings mean nothing");
    }
    let data = gen::everyday(5000);
    let existing = (0..500).map(|i| gen::login(&format!("old{i}.example"), &format!("user{i}"), &format!("pw{i}"))).collect();
    let c = Case { name: "everyday".into(), data, existing, later: vec![] };
    let want = Reference::Kotlin.run(std::slice::from_ref(&c)).remove(0).answer;
    let Some(Answer::Plan { entries, .. }) = Answer::read(&want) else { panic!("a plan") };
    println!("{} logins, {} bytes, {} in the vault; {RUNS} runs after {WARM} to warm up", entries.len(), c.data.len(), c.existing.len());
    assert_eq!(entries.len(), 5000);
    let ms = |n: u64| format!("{:.2} ms", n as f64 / 1e6);
    println!("| | median | fastest |\n|---|---:|---:|");
    for (name, r) in [("Kotlin (Java 17)", Reference::Kotlin), ("Swift", Reference::Swift)] {
        if !r.built() {
            println!("| {name}: its runner is not built | | |");
            continue;
        }
        let [m, f, im, ig] = r.bench(&c, WARM, RUNS);
        println!("| {name} | {} | {} |", ms(m), ms(f));
        println!("| of it, 5,000 random ids | {} | {} |", ms(im), ms(ig));
    }
    let Some(blood) = Blood::load() else { return };
    assert!(blood.run(&c).unwrap().0.bytes() == want, "the answers differ");
    let t = time(WARM, RUNS, || {
        std::hint::black_box(blood.import(&c.data, &vault(&c.existing)).unwrap().ok().unwrap());
    });
    println!("| Blood, the whole import | {} | {} |", ms(t.median_ns), ms(t.fastest_ns));
    // The parts that are Blood's.
    let v = vault(&c.existing);
    let read = blood.read(&c.data).unwrap();
    let t = time(WARM, RUNS, || {
        std::hint::black_box(blood.read(&c.data).unwrap());
    });
    println!("| Blood, read alone | {} | {} |", ms(t.median_ns), ms(t.fastest_ns));
    let t = time(WARM, RUNS, || {
        std::hint::black_box(blood.ask(&read[1..]).unwrap());
    });
    println!("| Blood, ask alone | {} | {} |", ms(t.median_ns), ms(t.fastest_ns));
    let t = time(WARM, RUNS, || {
        std::hint::black_box(vault(&c.existing));
    });
    println!("| the caller: framing the vault ({} bytes) | {} | {} |", v.len(), ms(t.median_ns), ms(t.fastest_ns));
    println!("\nTraps in the timed calls: {}", blood.lib.traps());
}

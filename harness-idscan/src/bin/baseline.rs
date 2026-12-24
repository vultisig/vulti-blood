//! Times the idscan seam, Rust and Blood through the same C symbols:
//! `cargo run --release -p vb-idscan --bin baseline`. One run is `CALLS`
//! calls of one operation (a call takes microseconds); the table is per call.

use std::hint::black_box;
use vb_idscan::{gen, BloodSeam, CSeam, Idscan};
use vb_kit::{debug_build, time};

const CALLS: usize = 500;
const WARM: usize = 5;
const RUNS: usize = 41;

fn main() {
    let page = [
        "UTOPIA", "PASSPORT", "PASSEPORT", "Type / Type", "P", "Code / Code", "UTO",
        "Passport No. / N° du passeport", "L898902C3", "Surname / Nom", "ERIKSSON",
        "Given names / Prénoms", "ANNA MARIA", "Nationality / Nationalité", "UTOPIAN",
        "Date of birth / Date de naissance", "12 AUG 74", "Personal No. / N° personnel",
        "Z E 184226 B", "Sex / Sexe", "F", "Place of birth / Lieu de naissance", "ZENITH",
        "Date of issue / Date de délivrance", "16 APR 07", "Authority / Autorité", "PASSPORT OFFICE",
        "Date of expiry / Date d'expiration", "15 APR 12", gen::TD3[0], gen::TD3[1],
    ];
    let front = [
        "NORTHERN TERRITORY OF AUSTRALIA", "DRIVER LICENCE", "SAM ALEX", "SAMPLE", "12 EXAMPLE ST",
        "DARWIN NT 0800", "LICENCE EXPIRY  DATE OF BIRTH", "20-05-2027  03-07-1985",
        "3. LICENDE NO", "012345678", "Class C", "LR", "MR",
    ];
    let back = [
        "CONDITIONS", "S  Glasses or corrective lenses", "Date of issue 21 MAY 2022",
        "Change of address: tell the registry within 14 days", "Motor Vehicle Registry",
        "3. LICENCE NUMBER", "4. CLASS", "5. CONDITIONS", "13. CARD NUMBER", "13. 7654321",
    ];
    let cases = [
        ("a passport page, 31 lines", gen::mrz(&page)),
        ("a US licence barcode, 24 elements", gen::aamva(gen::US)),
        ("a licence's two sides, 23 lines", gen::printed(&front, &back)),
    ];
    let blood = BloodSeam::load_or_skip();
    println!(
        "idscan seam, {} {}, {} build, per call: median and fastest of {RUNS} runs of {CALLS} calls after {WARM} warm-up\n",
        std::env::consts::OS,
        std::env::consts::ARCH,
        if debug_build() { "DEBUG (not a baseline)" } else { "release" },
    );
    println!("| Operation | Input | Output | Implementation | Median | Fastest | Blood / Rust |");
    println!("|---|---:|---:|---|---:|---:|---:|");
    for (what, c) in &cases {
        let want = CSeam.run(c);
        let input: usize = c.args.iter().map(Vec::len).sum();
        let output = want.bytes().expect("an item").len();
        let run = |u: &dyn Idscan| {
            let t = time(WARM, RUNS, || {
                for _ in 0..CALLS {
                    black_box(u.run(black_box(c)));
                }
            });
            (t.median_ns as f64 / 1e3 / CALLS as f64, t.fastest_ns as f64 / 1e3 / CALLS as f64)
        };
        let row = |name: &str, (m, f): (f64, f64), ratio: String| {
            println!("| `{}`: {what} | {input} B | {output} B | {name} | {m:.2} us | {f:.2} us | {ratio} |", c.op)
        };
        let rust = run(&CSeam);
        row("Rust, C seam", rust, String::new());
        if let Some(b) = &blood {
            assert!(b.run(c) == want, "a wrong answer is not timed");
            let t = run(b);
            row("Blood, C seam", t, format!("{:.2}x", t.0 / rust.0));
        }
    }
}

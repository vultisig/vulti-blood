//! NIST's own ACVP vectors for ML-KEM-768 (FIPS 203), against both sides:
//! the Blood package and libcrux-ml-kem (as Vulti's core calls it, which
//! picks AVX2 or NEON by the machine, and its portable code).
//!
//! Ignored by default because the vectors have to be fetched first:
//!   vectors/acvp/fetch.sh
//!   cd harness/mlkem && cargo test --release --test acvp -- --ignored --nocapture
//! What does not apply is printed and counted, never dropped silently.

#[path = "../../../vectors/acvp/acvp.rs"]
mod acvp;

use acvp::{groups, Json, Side, Table};
use vb_mlkem::{blood, reference, reference::Flavor, CT_LEN, DK_LEN, EK_LEN};

const SET: &str = "ML-KEM-768";
const RUST: [(&str, Flavor); 2] = [("libcrux", Flavor::Multiplexed), ("libcrux portable", Flavor::Portable)];

/// Blood, then the two forms of libcrux.
fn sides() -> [Side; 3] {
    [Side::new("Blood"), Side::new(RUST[0].0), Side::new(RUST[1].0)]
}

fn seed(a: &Json) -> [u8; 64] {
    let mut s = [0u8; 64];
    s[..32].copy_from_slice(&a.arr::<32>("d"));
    s[32..].copy_from_slice(&a.arr::<32>("z"));
    s
}

#[test]
#[ignore = "needs the vectors: vectors/acvp/fetch.sh"]
fn nist_acvp() {
    let mut table = Table::default();

    for g in groups("ML-KEM-keyGen-FIPS203", SET) {
        let mut s = sides();
        for (a, w) in &g.cases {
            let (tc, ek, dk) = (a.int("tcId"), w.arr::<EK_LEN>("ek"), w.arr::<DK_LEN>("dk"));
            let mine = blood::keygen(&seed(a));
            s[0].case(tc, &[("ek", mine.0 == ek), ("dk", mine.1 == dk)]);
            for (i, (_, f)) in RUST.iter().enumerate() {
                let r = reference::keygen(*f, &seed(a));
                s[i + 1].case(tc, &[("ek", r.0 == ek), ("dk", r.1 == dk)]);
            }
        }
        table.ran(&g, "key generation", s.into());
    }

    for file in ["ML-KEM-encapDecap-FIPS203", "ML-KEM-encapDecap-FIPS203-tr1"] {
        for g in groups(file, SET) {
            let mut s = sides();
            let function = g.ask.str("function").to_string();
            let from_seed = matches!(g.ask.get("keyFormat"), Some(Json::Str(k)) if k == "seed");
            let what = if from_seed { format!("{function}, key from its seed") } else { function.clone() };
            for (a, w) in &g.cases {
                let tc = a.int("tcId");
                match function.as_str() {
                    "encapsulation" => {
                        let (ek, m) = (a.arr::<EK_LEN>("ek"), a.arr::<32>("m"));
                        let (c, k) = (w.arr::<CT_LEN>("c"), w.arr::<32>("k"));
                        let mine = blood::encaps(&ek, &m);
                        s[0].case(tc, &[("accepted, c", mine.is_ok_and(|r| r.0 == c)), ("k", mine.is_ok_and(|r| r.1 == k))]);
                        for (i, (_, f)) in RUST.iter().enumerate() {
                            let r = reference::encaps(*f, &ek, &m);
                            s[i + 1].case(tc, &[("c", r.0 == c), ("k", r.1 == k)]);
                        }
                    }
                    "decapsulation" => {
                        let (c, k) = (a.arr::<CT_LEN>("c"), w.arr::<32>("k"));
                        // Each side expands the seed itself, as Vulti does.
                        let mine = if from_seed { blood::keygen(&seed(a)).1 } else { a.arr::<DK_LEN>("dk") };
                        s[0].case(tc, &[
                            ("k, checked", blood::decaps(&mine, &c) == Ok(k)),
                            ("k, as libcrux", blood::decaps_internal(&mine, &c) == k),
                        ]);
                        for (i, (_, f)) in RUST.iter().enumerate() {
                            let dk = if from_seed { reference::keygen(*f, &seed(a)).1 } else { a.arr::<DK_LEN>("dk") };
                            s[i + 1].case(tc, &[("k", reference::decaps(*f, &dk, &c) == k)]);
                        }
                    }
                    "encapsulationKeyCheck" => {
                        let (ek, ok) = (a.hex("ek"), w.bool("testPassed"));
                        s[0].case(tc, &[("verdict", blood::check_ek(&ek) == ok)]);
                        // libcrux takes the key by its exact length.
                        let ek: [u8; EK_LEN] = ek.try_into().expect("length of ek");
                        for (i, (_, f)) in RUST.iter().enumerate() {
                            s[i + 1].case(tc, &[("verdict", reference::check_ek(*f, &ek) == ok)]);
                        }
                    }
                    "decapsulationKeyCheck" => {
                        let (dk, ok) = (a.hex("dk"), w.bool("testPassed"));
                        s[0].case(tc, &[("verdict", blood::check_dk(&dk) == ok)]);
                        // One check for both forms of libcrux; the ciphertext
                        // it also takes is not looked at.
                        let dk: [u8; DK_LEN] = dk.try_into().expect("length of dk");
                        s[1].case(tc, &[("verdict", reference::check_dk(&dk, &[0; CT_LEN]) == ok)]);
                    }
                    other => panic!("{file}: unknown function {other}"),
                }
            }
            let ran = s.into_iter().filter(|s| s.cases > 0).collect();
            table.ran(&g, &what, ran);
        }
    }

    table.finish(&[("Blood", 167), ("libcrux", 167), ("libcrux portable", 147)], 0);
}

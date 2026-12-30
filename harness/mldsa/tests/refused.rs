//! Signatures that a single check of verification refuses. The random changes of
//! differential.rs rarely reach these: another check refuses first.
//!
//! The first test makes its own. The second reads Google's Wycheproof vectors
//! and is ignored until they are fetched:
//!   vectors/wycheproof/fetch.sh
//!   cd harness/mldsa && cargo test --release --test refused -- --ignored --nocapture
//! WYCHEPROOF_DIR names another folder.

#[path = "../../../vectors/acvp/acvp.rs"]
mod acvp;

use acvp::Json;
use std::collections::BTreeMap;
use vd_mldsa::{blood, params, rust, Rng, CONTEXT, LENGTH, MALFORMED_HINT, OK};

/// The hint says more than OMEGA indices, and every index up to OMEGA is in
/// order: only the check of the count itself refuses it. Without that check the
/// port reads the counts as indices, and past the end of the signature.
#[test]
fn a_hint_count_above_omega_alone() {
    let p = params();
    let mut rng = Rng::new(0x6d6c_6473_615f_0011);
    let mut seed = [0u8; 32];
    rng.fill(&mut seed);
    let (mut pk, mut sk) = (vec![0u8; p.pk_len], vec![0u8; p.sk_len]);
    rust::keygen(&p, seed, &mut pk, &mut sk);
    let mut good = vec![0u8; p.sig_len];
    assert_eq!(rust::sign(&p, &sk, b"m", b"", [0; 32], &mut good), OK);
    let mut cases = 0;
    for row in 0..p.k {
        for count in p.omega + 1..=255 {
            let mut sig = good.clone();
            let hint = &mut sig[p.hint_at()..];
            for (i, b) in hint[..p.omega].iter_mut().enumerate() {
                *b = i as u8;
            }
            // Rows before `row` are empty; the rows from it on say `count`.
            for i in 0..p.k {
                hint[p.omega + i] = if i < row { 0 } else { count as u8 };
            }
            let r = rust::verify(&p, &pk, b"m", b"", &sig);
            assert_eq!(r, MALFORMED_HINT, "libcrux, row {row}, count {count}");
            assert_eq!(blood::verify(&pk, b"m", b"", &sig), r, "row {row}, count {count}");
            cases += 1;
        }
    }
    // The same indices with the count OMEGA are well-formed: refused later.
    let mut sig = good.clone();
    let hint = &mut sig[p.hint_at()..];
    for (i, b) in hint[..p.omega].iter_mut().enumerate() {
        *b = i as u8;
    }
    hint[p.omega..].fill(p.omega as u8);
    let r = rust::verify(&p, &pk, b"m", b"", &sig);
    assert!(r != OK && r != MALFORMED_HINT, "{r}");
    assert_eq!(blood::verify(&pk, b"m", b"", &sig), r);
    println!("{cases} counts above omega, and omega itself");
}

/// Wycheproof's ML-DSA verification cases, through both sides: the same answer
/// as each other, code by code, and as the file says. Among them signatures whose
/// z is out of range and that verify in every other respect.
#[test]
#[ignore = "needs the vectors: vectors/wycheproof/fetch.sh"]
fn wycheproof() {
    let p = params();
    if p.k != 6 {
        println!("the vectors are those of ML-DSA-65; built for {}", p.name());
        return;
    }
    let dir = std::env::var("WYCHEPROOF_DIR").unwrap_or_else(|_| concat!(env!("CARGO_MANIFEST_DIR"), "/../../target/wycheproof").into());
    let text = std::fs::read(format!("{dir}/mldsa_65_verify_test.json")).expect("vectors/wycheproof/fetch.sh first");
    let file = acvp::parse(&text);
    assert_eq!(file.str("algorithm"), "ML-DSA-65");
    let (mut n, mut lengths) = (0, 0);
    let mut by_code = BTreeMap::<i32, usize>::new();
    let mut by_flag = BTreeMap::<String, usize>::new();
    let mut wrong = Vec::new();
    for g in file.list("testGroups") {
        let pk = g.hex("publicKey");
        for t in g.list("tests") {
            let id = t.int("tcId");
            let (msg, sig) = (t.hex("msg"), t.hex("sig"));
            let ctx = if t.get("ctx").is_some() { t.hex("ctx") } else { Vec::new() };
            let valid = match t.str("result") {
                "valid" => true,
                "invalid" => false,
                other => panic!("result {other}"),
            };
            // libcrux takes arrays: a wrong length has no answer there.
            let r = if pk.len() != p.pk_len || sig.len() != p.sig_len {
                lengths += 1;
                // The port looks at the context first.
                if ctx.len() > 255 { CONTEXT } else { LENGTH }
            } else {
                rust::verify(&p, &pk, &msg, &ctx, &sig)
            };
            let b = blood::verify(&pk, &msg, &ctx, &sig);
            if b != r || (b == OK) != valid {
                wrong.push((id, b, r, valid));
            }
            *by_code.entry(r).or_default() += 1;
            for f in t.list("flags") {
                if let Json::Str(f) = f {
                    *by_flag.entry(f.clone()).or_default() += 1;
                }
            }
            n += 1;
        }
    }
    println!("{n} cases, {lengths} of a wrong length; answers by code {by_code:?}; by flag {by_flag:?}");
    assert!(wrong.is_empty(), "{} wrong (tcId, blood, libcrux, valid): {:?}", wrong.len(), &wrong[..wrong.len().min(8)]);
    assert_eq!(n as i64, file.int("numberOfTests"));
}

//! NIST's own ACVP vectors for ML-DSA (FIPS 204), against both sides: the
//! Blood package and libcrux-ml-dsa through the entry points of the harness.
//! The parameter set is the one the Blood library was built for (65).
//!
//! Ignored by default because the vectors have to be fetched first:
//!   vectors/acvp/fetch.sh
//!   cd harness/mldsa && cargo test --release --test acvp -- --ignored --nocapture
//! What does not apply is printed and counted, never dropped silently.

#[path = "../../../vectors/acvp/acvp.rs"]
mod acvp;

use acvp::{groups, Group, Json, Side, Table};
use vd_mldsa::{blood, params, rust, OK};

const NO_PREHASH: &str = "HashML-DSA: not in the port, not used by Vulti's core";
const NO_MU: &str = "external mu: neither side takes mu";

fn has(g: &Group, k: &str, v: &str) -> bool {
    matches!(g.ask.get(k), Some(Json::Str(s)) if s == v)
}

/// None when the group applies; the call it goes through is `external`.
fn why_not(g: &Group) -> Option<&'static str> {
    if has(g, "preHash", "preHash") {
        Some(NO_PREHASH)
    } else if matches!(g.ask.get("externalMu"), Some(Json::Bool(true))) {
        Some(NO_MU)
    } else {
        None
    }
}

fn external(g: &Group) -> bool {
    match g.ask.str("signatureInterface") {
        "external" => {
            assert_eq!(g.ask.str("preHash"), "pure");
            true
        }
        "internal" => {
            assert!(!g.ask.bool("externalMu"));
            false
        }
        other => panic!("signatureInterface {other}"),
    }
}

fn describe(g: &Group, what: &str) -> String {
    let mut s = format!("{what}, {}", g.ask.str("signatureInterface"));
    if let Some(Json::Str(p)) = g.ask.get("preHash") {
        s += &format!(" {p}");
    }
    if let Some(Json::Bool(m)) = g.ask.get("externalMu") {
        s += if *m { " mu" } else { " message" };
    }
    if let Some(Json::Bool(d)) = g.ask.get("deterministic") {
        s += if *d { ", deterministic" } else { ", hedged" };
    }
    if let Some(Json::Str(k)) = g.ask.get("keyFormat") {
        s += &format!(", {k} key");
    }
    s
}

/// The 32 random bytes of a signature: zero for the deterministic form.
fn rnd(g: &Group, a: &Json) -> [u8; 32] {
    if g.ask.bool("deterministic") {
        assert!(a.get("rnd").is_none());
        [0; 32]
    } else {
        a.arr("rnd")
    }
}

#[test]
#[ignore = "needs the vectors: vectors/acvp/fetch.sh"]
fn nist_acvp() {
    let p = params();
    println!("built for {}", p.name());
    let mut table = Table::default();
    let both = || [Side::new("Blood"), Side::new("libcrux")];

    for g in groups("ML-DSA-keyGen-FIPS204", p.name()) {
        let mut s = both();
        for (a, w) in &g.cases {
            let (tc, seed) = (a.int("tcId"), a.arr::<32>("seed"));
            let (want_pk, want_sk) = (w.hex("pk"), w.hex("sk"));
            let (mut pk, mut sk) = (vec![0; p.pk_len], vec![0; p.sk_len]);
            let r = blood::keygen(&seed, &mut pk, &mut sk);
            s[0].case(tc, &[("pk", r == OK && pk == want_pk), ("sk", r == OK && sk == want_sk)]);
            let (mut pk, mut sk) = (vec![0; p.pk_len], vec![0; p.sk_len]);
            rust::keygen(&p, seed, &mut pk, &mut sk);
            s[1].case(tc, &[("pk", pk == want_pk), ("sk", sk == want_sk)]);
        }
        table.ran(&g, "key generation", s.into());
    }

    for file in ["ML-DSA-sigGen-FIPS204", "ML-DSA-sigGen-FIPS204-tr1"] {
        for g in groups(file, p.name()) {
            let what = describe(&g, "signing");
            if let Some(why) = why_not(&g) {
                table.skipped(&g, &what, why);
                continue;
            }
            let (ext, from_seed) = (external(&g), has(&g, "keyFormat", "seed"));
            let mut s = both();
            for (a, w) in &g.cases {
                let (tc, msg, rnd, want) = (a.int("tcId"), a.hex("message"), rnd(&g, a), w.hex("signature"));
                let ctx = if ext { a.hex("context") } else { Vec::new() };
                // Each side expands a seed itself, as Vulti does.
                let (mut pk, mut sk) = (vec![0; p.pk_len], vec![0; p.sk_len]);
                if from_seed {
                    assert_eq!(blood::keygen(&a.hex("seed"), &mut pk, &mut sk), OK);
                } else {
                    sk = a.hex("sk");
                }
                let mut sig = vec![0; p.sig_len];
                let r = if ext {
                    blood::sign(&sk, &msg, &ctx, &rnd, &mut sig)
                } else {
                    blood::sign_internal(&sk, &msg, &rnd, &mut sig)
                };
                s[0].case(tc, &[("signature", r == OK && sig == want)]);

                if from_seed {
                    rust::keygen(&p, a.arr("seed"), &mut pk, &mut sk);
                }
                let mut sig = vec![0; p.sig_len];
                let r = if ext {
                    rust::sign(&p, &sk, &msg, &ctx, rnd, &mut sig)
                } else {
                    rust::sign_internal(&p, &sk, &msg, rnd, &mut sig)
                };
                s[1].case(tc, &[("signature", r == OK && sig == want)]);
            }
            table.ran(&g, &what, s.into());
        }
    }

    let (mut accepted, mut same_reason) = (0, 0);
    for g in groups("ML-DSA-sigVer-FIPS204", p.name()) {
        let what = describe(&g, "verification");
        if let Some(why) = why_not(&g) {
            table.skipped(&g, &what, why);
            continue;
        }
        let ext = external(&g);
        let mut s = both();
        for (a, w) in &g.cases {
            let (tc, pk, msg, sig) = (a.int("tcId"), a.hex("pk"), a.hex("message"), a.hex("signature"));
            assert_eq!((pk.len(), sig.len()), (p.pk_len, p.sig_len), "tcId {tc}: lengths");
            let ok = w.bool("testPassed");
            let (mine, theirs) = if ext {
                let ctx = a.hex("context");
                (blood::verify(&pk, &msg, &ctx, &sig), rust::verify(&p, &pk, &msg, &ctx, &sig))
            } else {
                (blood::verify_internal(&pk, &msg, &sig), rust::verify_internal(&p, &pk, &msg, &sig))
            };
            // A trap or a wrong length is no verdict on the signature.
            s[0].case(tc, &[("verdict", mine >= OK && (mine == OK) == ok)]);
            s[1].case(tc, &[("verdict", theirs >= OK && (theirs == OK) == ok)]);
            accepted += ok as usize;
            same_reason += (mine == theirs) as usize;
        }
        table.ran(&g, &what, s.into());
    }
    println!("verification: NIST accepts {accepted}; same result code from both sides: {same_reason}/30");
    table.finish(&[("Blood", 235), ("libcrux", 235)], 210);
    assert_eq!(same_reason, 30);
}

/// The pre-hash form libcrux has and neither the port nor Vulti's core uses:
/// HashML-DSA-65 with SHAKE-128. libcrux alone, for completeness.
#[test]
#[ignore = "needs the vectors: vectors/acvp/fetch.sh"]
fn nist_acvp_libcrux_prehash_shake128() {
    use libcrux_ml_dsa::ml_dsa_65::{self as lib, MLDSA65Signature, MLDSA65SigningKey, MLDSA65VerificationKey};
    let (mut table, mut other) = (Table::default(), 0);
    for file in ["ML-DSA-sigGen-FIPS204", "ML-DSA-sigGen-FIPS204-tr1", "ML-DSA-sigVer-FIPS204"] {
        for g in groups(file, "ML-DSA-65") {
            if !has(&g, "preHash", "preHash") {
                continue;
            }
            let mut s = Side::new("libcrux SHAKE-128");
            for (a, w) in &g.cases {
                if a.str("hashAlg") != "SHAKE-128" {
                    other += 1;
                    continue;
                }
                let (tc, msg, ctx) = (a.int("tcId"), a.hex("message"), a.hex("context"));
                if file.contains("sigVer") {
                    let pk = MLDSA65VerificationKey::new(a.arr("pk"));
                    let r = lib::verify_pre_hashed_shake128(&pk, &msg, &ctx, &MLDSA65Signature::new(a.arr("signature")));
                    s.case(tc, &[("verdict", r.is_ok() == w.bool("testPassed"))]);
                } else {
                    let sk = if has(&g, "keyFormat", "seed") {
                        lib::generate_key_pair(a.arr("seed")).signing_key
                    } else {
                        MLDSA65SigningKey::new(a.arr("sk"))
                    };
                    let r = lib::sign_pre_hashed_shake128(&sk, &msg, &ctx, rnd(&g, a));
                    s.case(tc, &[("signature", r.is_ok_and(|x| x.as_ref()[..] == w.hex("signature")[..]))]);
                }
            }
            table.ran(&g, &describe(&g, "pre-hash"), vec![s]);
        }
    }
    println!("pre-hash cases with other hashes, which libcrux does not offer: {other}");
    table.finish(&[("libcrux SHAKE-128", 9)], 0);
    assert_eq!(other, 96);
}

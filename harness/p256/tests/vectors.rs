//! The published vectors (tests/vectors_data.rs, generated from the cached
//! crate sources by gen-vectors.py) through both sides: Blood gives the
//! published answer, and so does the Rust crate, so a vector that was read
//! wrongly cannot agree with a bug. The same vectors are Blood tests in
//! blood/p256/vectors_tests.blood.

use vp_p256::*;

#[path = "vectors_data.rs"]
mod data;

fn point(x: &str, y: &str) -> Vec<u8> {
    unhex(&format!("04{x}{y}"))
}

#[test]
fn k_g() {
    for [k, x, y] in data::MUL {
        let want = Ok(point(x, y));
        assert_eq!(blood::mul_base(&unhex(k), 0), want, "blood, k = {k}");
        assert_eq!(rust::mul_base(&unhex(k), 0), want, "rust, k = {k}");
        assert_eq!(blood::mul(&unhex(k), &point(data::MUL[0][1], data::MUL[0][2]), 0), want);
    }
    println!("k G: {} vectors", data::MUL.len());
}

#[test]
fn doublings() {
    let mut x = unhex(data::DBL[0][0]);
    for [want] in data::DBL {
        assert_eq!(hex(&x), *want);
        let b = blood::field(ADD, &x, &x);
        assert_eq!(b, rust::field(ADD, &x, &x));
        x = b.unwrap();
    }
    println!("2^i mod p: {} vectors", data::DBL.len());
}

#[test]
fn siggen() {
    for [d, qx, qy, _k, m, r, s] in data::SIGGEN {
        let key = point(qx, qy);
        assert_eq!(blood::mul_base(&unhex(d), 0), Ok(key.clone()));
        let sig = unhex(&format!("{r}{s}"));
        // The vector's own nonce is used by the Blood test; here its
        // signature verifies on both sides as a digest.
        assert_eq!(blood::verify(PREHASH_FIXED, &key, &unhex(m), &sig), VALID);
        assert_eq!(rust::verify(PREHASH_FIXED, &key, &unhex(m), &sig), VALID);
    }
    println!("FIPS 186-4 SigGen: {} vectors", data::SIGGEN.len());
}

#[test]
fn rfc6979() {
    for [x, msg, sig] in data::RFC6979 {
        assert_eq!(blood::sign(MSG_FIXED, &unhex(x), &unhex(msg)), Ok(unhex(sig)));
        assert_eq!(rust::sign(MSG_FIXED, &unhex(x), &unhex(msg)), Ok(unhex(sig)));
    }
    for [x, digest, sig] in data::PREHASH {
        assert_eq!(blood::sign(PREHASH_FIXED, &unhex(x), &unhex(digest)), Ok(unhex(sig)));
        assert_eq!(rust::sign(PREHASH_FIXED, &unhex(x), &unhex(digest)), Ok(unhex(sig)));
    }
    println!("RFC 6979 A.2.5: {} vectors, and {} of a longer digest", data::RFC6979.len(), data::PREHASH.len());
}

#[test]
fn rfc9380() {
    let dst = unhex(data::H2C_DST);
    for [msg, px, py, ..] in data::H2C {
        let want = Ok(point(px, py));
        assert_eq!(blood::hash_to_curve(&dst, &unhex(msg), 0), want);
        assert_eq!(rust::hash_to_curve(&dst, &unhex(msg), 0), want);
    }
    for [dst, msg, uniform] in data::XMD {
        let want = Ok(unhex(uniform));
        assert_eq!(blood::expand_xmd(&unhex(dst), &unhex(msg), uniform.len() / 2), want);
        assert_eq!(rust::expand_xmd(&unhex(dst), &unhex(msg), uniform.len() / 2), want);
    }
    println!("RFC 9380 J.1.1: {} vectors; K.1: {}", data::H2C.len(), data::XMD.len());
}

#[test]
fn wycheproof() {
    let (mut valid, mut invalid, mut unparsed) = (0, 0, 0);
    for (i, [x, y, msg, der, pass]) in data::WYCHEPROOF.iter().enumerate() {
        let key = point(x, y);
        let want = if *pass == "1" { VALID } else { INVALID };
        let b = blood::verify(MSG_DER, &key, &unhex(msg), &unhex(der));
        let r = rust::verify(MSG_DER, &key, &unhex(msg), &unhex(der));
        assert_eq!(b, r, "vector {i}: blood and rust differ");
        // A signature that does not parse is as good as one that is wrong.
        assert_eq!(if b == BAD_SIG { INVALID } else { b }, want, "vector {i}");
        match b { VALID => valid += 1, INVALID => invalid += 1, _ => unparsed += 1 }
    }
    println!("Wycheproof: {} vectors: {valid} valid, {invalid} not valid, {unparsed} refused as not DER or out of range",
             data::WYCHEPROOF.len());
}

/// What the Blood tests write out by hand (p256_tests.blood), against the
/// crate: so that no expectation there stands on memory alone.
#[test]
fn written_out_in_the_blood_tests() {
    let one = unhex(&format!("{:0>64}", "1"));
    let zero = vec![0u8; 32];
    // "reduction of wide numbers"
    let w = unhex(&format!("01{}", "00".repeat(32)));
    assert_eq!(hex(&rust::field(WIDE, &w, &[]).unwrap()), "00000000fffffffeffffffffffffffffffffffff000000000000000000000001");
    assert_eq!(hex(&rust::scalar(WIDE, &w, &[]).unwrap()), "00000000ffffffff00000000000000004319055258e8617b0c46353d039cdaaf");
    assert_eq!(hex(&rust::field(WIDE, &[0xff; 64], &[]).unwrap()), "00000004fffffffdfffffffffffffffefffffffbffffffff0000000000000002");
    // "field: the edges of p"
    let pm1 = be_add(&rust::prime(), -1);
    assert_eq!(hex(&rust::field(ADD, &pm1, &pm1).unwrap()), "ffffffff00000001000000000000000000000000fffffffffffffffffffffffd");
    assert_eq!(rust::field(SQRT, &pm1, &[]), Err(NONE));
    assert_eq!(rust::field(INV, &zero, &[]), Err(NONE));
    // "der: shapes and strictness"
    let sig11 = [one.clone(), one.clone()].concat();
    assert_eq!(hex(&rust::sig_to_der(&sig11).unwrap()), "3006020101020101");
    let mut high = vec![0u8; 32];
    high[0] = 0x80;
    assert_eq!(hex(&rust::sig_to_der(&[high.clone(), one.clone()].concat()).unwrap()),
               format!("3026022100{}020101", hex(&high)));
    let nm1 = be_add(&rust::order(), -1);
    assert_eq!(rust::sig_to_der(&[nm1, nm1].concat()).unwrap().len(), 72);
    for bad in ["3006020100020101", "300702020001020101", "3006020180020101", "30050200020101", "308106020101020101",
                "300602010102010100", "3007020101020101", "30060201010201", "3106020101020101", "3006030101020101",
                "3006020101040101", "3080020101020101", "3003020101", "3009020101020101020101", "30", ""] {
        assert_eq!(rust::sig_from_der(&unhex(bad)), Err(BAD_SIG), "{bad}");
        assert_eq!(blood::sig_from_der(&unhex(bad)), Err(BAD_SIG), "{bad}");
    }
    // "points: what decode takes and refuses": x = 0 is on the curve.
    let mut x0 = vec![2u8];
    x0.extend(&zero);
    assert!(rust::point(&x0, 0).is_ok());
    assert_eq!(blood::point(&x0, 0), rust::point(&x0, 0));
}

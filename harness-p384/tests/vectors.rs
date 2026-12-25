//! The published vectors (tests/vectors_data.rs, generated from the cached
//! crate sources by gen-vectors.py) through both sides: Blood gives the
//! published answer, and so does the Rust crate, so a vector that was read
//! wrongly cannot agree with a bug. The same vectors are Blood tests in
//! blood/p384/vectors_tests.blood.

use vq_p384::*;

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
    println!("RFC 6979 A.2.6: {} vectors, and {} of a shorter digest", data::RFC6979.len(), data::PREHASH.len());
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

/// What the Blood tests write out by hand (p384_tests.blood), against the
/// crate: so that no expectation there stands on memory alone.
#[test]
fn written_out_in_the_blood_tests() {
    let one = unhex(&format!("{:0>96}", "1"));
    let zero = vec![0u8; 48];
    // "reduction of wide numbers"
    let w = unhex(&format!("01{}", "00".repeat(48)));
    assert_eq!(hex(&rust::field(WIDE, &w, &[]).unwrap()), "000000000000000000000000000000000000000000000000000000000000000100000000ffffffffffffffff00000001");
    assert_eq!(hex(&rust::scalar(WIDE, &w, &[]).unwrap()), "000000000000000000000000000000000000000000000000389cb27e0bc8d220a7e5f24db74f58851313e695333ad68d");
    assert_eq!(hex(&rust::field(WIDE, &[0xff; 96], &[]).unwrap()), "000000000000000000000000000000010000000200000000fffffffe000000000000000200000000fffffffe00000000");
    // "field: the edges of p"
    let pm1 = be_add(&rust::prime(), -1);
    assert_eq!(hex(&rust::field(ADD, &pm1, &pm1).unwrap()), "fffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffeffffffff0000000000000000fffffffd");
    assert_eq!(rust::field(SQRT, &pm1, &[]), Err(NONE));
    assert_eq!(rust::field(INV, &zero, &[]), Err(NONE));
    // "der: shapes and strictness"
    let sig11 = [one.clone(), one.clone()].concat();
    assert_eq!(hex(&rust::sig_to_der(&sig11).unwrap()), "3006020101020101");
    let mut high = vec![0u8; 48];
    high[0] = 0x80;
    assert_eq!(hex(&rust::sig_to_der(&[high.clone(), one.clone()].concat()).unwrap()),
               format!("3036023100{}020101", hex(&high)));
    let nm1 = be_add(&rust::order(), -1);
    assert_eq!(rust::sig_to_der(&[nm1, nm1].concat()).unwrap().len(), 104);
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
    // 49 bytes of value, and n as r.
    for bad in [format!("3036023101{}020101", "00".repeat(48)), format!("3036023100{}020101", hex(&rust::order()))] {
        assert_eq!(rust::sig_from_der(&unhex(&bad)), Err(BAD_SIG), "{bad}");
        assert_eq!(blood::sig_from_der(&unhex(&bad)), Err(BAD_SIG), "{bad}");
    }
    // "random scalars": zero is a scalar but not a key; n is neither.
    let stream = [&rust::order()[..], &zero, &unhex(data::MUL[0][1])].concat();
    assert_eq!(rust::random_scalar(&stream, 0).unwrap()[48], 2);
    assert_eq!(rust::random_scalar(&stream, 1).unwrap()[48], 3);
    assert_eq!(blood::random_scalar(&stream, 0), rust::random_scalar(&stream, 0));
    assert_eq!(blood::random_scalar(&stream, 1), rust::random_scalar(&stream, 1));
    assert_eq!(rust::random_scalar(&rust::order(), 0), Err(NONE));
}

/// group.rs `hash_to_scalar` and vault3.rs `p384_scalar` as a whole, for a
/// few inputs: SHA-384 of anything, less n once, is what both sides make of
/// the 48 bytes (the hashing itself is not this package's).
#[test]
fn hash_to_scalar_shape() {
    use sha2::Digest;
    for i in 0..1000u32 {
        let h = sha2::Sha384::digest(i.to_be_bytes());
        assert_eq!(blood::scalar(ONCE, &h, &[]), rust::scalar(ONCE, &h, &[]));
    }
    for edge in [[0xffu8; 48], rust::order(), be_add(&rust::order(), -1), be_add(&rust::order(), 1), [0u8; 48]] {
        let (b, r) = (blood::scalar(ONCE, &edge, &[]), rust::scalar(ONCE, &edge, &[]));
        assert_eq!(b, r);
        assert!(b.is_ok());
    }
}

//! size_none, and what Vulti's core uses of P-256, from blood: point
//! decoding, ECDH, ECDSA signing and verifying with DER, hash to curve.
use vp_p256::blood;
fn main() {
    let a: Vec<u8> = std::env::args().map(|s| s.len() as u8).collect();
    let k = [a[0] | 1; 32];
    let mut r = 0usize;
    if let Ok(p) = blood::mul_base(&k, 1) {
        r += blood::point(&p, 2).map_or(0, |v| v.len());
        r += blood::ecdh(&k, &p).map_or(0, |v| v.len());
        if let Ok(sig) = blood::sign(1, &k, &a) {
            r += blood::verify(1, &p, &a, &sig) as usize;
        }
    }
    r += blood::hash_to_curve(b"t", &a, 1).map_or(0, |v| v.len());
    std::process::exit((r & 127) as i32);
}

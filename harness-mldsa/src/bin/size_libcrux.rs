//! size_none, and key generation, signing and verification from
//! libcrux-ml-dsa (ML-DSA-65, as Vulti's core calls it).
use libcrux_ml_dsa::ml_dsa_65;
fn main() {
    let a: Vec<u8> = std::env::args().map(|s| s.len() as u8).collect();
    let seed = [a[0]; 32];
    let pair = ml_dsa_65::generate_key_pair(seed);
    let sig = ml_dsa_65::sign(&pair.signing_key, &a, b"x", seed).unwrap();
    let ok = ml_dsa_65::verify(&pair.verification_key, &a, b"x", &sig).is_ok();
    std::process::exit((ok as i32 + sig.as_ref()[0] as i32) & 127);
}

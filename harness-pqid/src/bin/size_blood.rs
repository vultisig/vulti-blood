//! size_none, and public(), sign and verify from the Blood port.
use vq_pqid::blood;
fn main() {
    let a: Vec<u8> = std::env::args().map(|s| s.len() as u8).collect();
    let seed = [a[0]; 32];
    let mut rnd = seed;
    let (mut pk, mut sig) = (vec![0u8; 1952], vec![0u8; 3309]);
    let mut r = blood::public(&seed, &mut pk);
    r += blood::sign(&seed, &a, &mut rnd, &mut sig);
    r += blood::verify(&pk, &a, &sig);
    std::process::exit((r + sig[0] as i32) & 127);
}

//! Binary size: the same small program with ML-KEM-768 key generation, the
//! key check, encapsulation and decapsulation from "libcrux_portable". Compare the
//! stripped sizes of size_none, size_blood, size_libcrux, size_libcrux_portable.
fn main() {
    let a = std::env::args().count() as u8;
    use vb_mlkem::reference::{self, Flavor::Portable as F};
    let s: [u8; 64] = std::array::from_fn(|i| i as u8 ^ a);
    let (ek, dk) = reference::keygen(F, &s);
    assert!(reference::check_ek(F, &ek));
    let (ct, ss) = reference::encaps(F, &ek, &[a; 32]);
    let back = reference::decaps(F, &dk, &ct);
    println!("{}", (ss == back) as u32);
}

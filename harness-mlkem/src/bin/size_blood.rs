//! Binary size: the same small program with ML-KEM-768 key generation, the
//! key check, encapsulation and decapsulation from "blood". Compare the
//! stripped sizes of size_none, size_blood, size_libcrux, size_libcrux_portable.
fn main() {
    let a = std::env::args().count() as u8;
    let s: [u8; 64] = std::array::from_fn(|i| i as u8 ^ a);
    let (ek, dk) = vb_mlkem::blood::keygen(&s);
    assert!(vb_mlkem::blood::check_ek(&ek));
    let (ct, ss) = vb_mlkem::blood::encaps(&ek, &[a; 32]).unwrap();
    let back = vb_mlkem::blood::decaps_internal(&dk, &ct);
    println!("{}", (ss == back) as u32);
}

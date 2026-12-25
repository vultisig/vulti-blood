//! Binary size: the same small program with ML-KEM-768 key generation, the
//! key check, encapsulation and decapsulation from "none". Compare the
//! stripped sizes of size_none, size_blood, size_libcrux, size_libcrux_portable.
fn main() {
    let a = std::env::args().count() as u8;
    let s: [u8; 64] = std::array::from_fn(|i| i as u8 ^ a);
    println!("{}", s.iter().map(|&b| b as u32).sum::<u32>());
}

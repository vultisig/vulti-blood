//! Prints the constants of tests/wipe.rs: for its fixed inputs, the values
//! Blood computes on the way and must wipe, each MASKED (every byte XOR
//! 0xff) so that the test's own text does not hold what it searches for.
//! These are test values, not secrets. tests/wipe.rs checks them again.
use vk_keys::rust;

fn masked(b: &[u8]) -> String {
    hex::encode(b.iter().map(|x| !x).collect::<Vec<u8>>())
}

fn main() {
    let a: Vec<String> = std::env::args().collect();
    let (k_hex, s_hex, nonce_hex) = (&a[1], &a[2], &a[3]);
    let key = rust::key_of(k_hex.as_bytes());
    let shared = hex::decode(s_hex).unwrap();
    let nonce = hex::decode(nonce_hex).unwrap();
    let d = rust::hkdf32(&shared, b"wipe test key");
    println!("const D_MASKED: &str = \"{}\";", masked(&d));
    println!("const PRK_MASKED: &str = \"{}\";", masked(&rust::hkdf_prk(&shared)));
    println!("const SUBKEY_MASKED: &str = \"{}\";", masked(&rust::subkey(&key, &nonce)));
    println!("const PB_MASKED: &str = \"{}\";", masked(&rust::pbkdf2(b"wipe test passphrase", b"wipe test salt!!", 1000)));
    let mut sealed = [0u8; 49];
    let n = rust::seal(&d, &mut rust::Stream::new(&nonce), b"aad", b"under key", &mut sealed);
    println!("const SEALED_D: &str = \"{}\";", hex::encode(&sealed[..n]));
    // The subkey of that seal (key D, same nonce).
    println!("const SUBKEY_D_MASKED: &str = \"{}\";", masked(&rust::subkey(&d, &nonce)));
}

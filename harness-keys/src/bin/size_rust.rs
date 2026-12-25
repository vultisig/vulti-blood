//! Every operation once, with the Rust crates: for its size.
use vk_keys::rust;
fn main() {
    let a: Vec<String> = std::env::args().collect();
    let text = a.get(1).map_or(&b"808182838485868788898a8b8c8d8e8f909192939495969798999a9b9c9d9e9f"[..], |s| s.as_bytes());
    let key = rust::key_of(text);
    let mut sealed = [0u8; 45];
    let mut st = rust::Stream::new(text);
    let n = rust::seal(&key, &mut st, b"aad", b"plain", &mut sealed);
    let mut plain = [0u8; 5];
    let r = rust::open(&key, b"aad", &sealed[..n], &mut plain);
    let tag = rust::hmac(&key, text);
    let ok = rust::hmac_verify(&key, text, &tag);
    let d = rust::hkdf32(text, b"info");
    let h = rust::sha256(text);
    let p = rust::stretch(text, b"salt", 4);
    let x = rust::hex_round(text).map_or(0, |d| d[0]);
    println!("{r} {ok} {} {} {} {x} {}", d[0], h[0], p[0], rust::file_key_hex(&mut st)[0]);
}

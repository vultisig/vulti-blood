//! Every operation once, with blood/keys: for its size.
use vk_keys::blood;
fn main() {
    let a: Vec<String> = std::env::args().collect();
    let text = a.get(1).map_or(&b"808182838485868788898a8b8c8d8e8f909192939495969798999a9b9c9d9e9f"[..], |s| s.as_bytes());
    let mut sealed = [0u8; 45];
    let n = blood::seal(text, b"aad", b"plain", &mut sealed);
    let mut plain = [0u8; 5];
    let r = blood::open(text, b"aad", &sealed[..n.max(0) as usize], &mut plain);
    let mut tag = [0u8; 32];
    blood::hmac(text, text, &mut tag);
    let ok = blood::hmac_verify(text, text, &tag);
    let mut d = [0u8; 32];
    blood::hkdf_tag(text, b"info", &mut d);
    blood::hkdf_key_hmac(text, b"info", text, &mut tag);
    let mut h = [0u8; 32];
    blood::sha256(text, u64::MAX, &mut h);
    let mut p = [0u8; 32];
    blood::stretch(text, b"salt", 4, &mut p);
    let mut x = [0u8; 64];
    blood::hex_round(text, &mut x);
    let mut k = [0u8; 64];
    blood::file_key_hex(&mut k);
    blood::random(&mut d);
    println!("{r} {ok} {} {} {} {} {}", d[0], h[0], p[0], x[0], k[0]);
}

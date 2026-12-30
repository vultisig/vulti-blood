//! What of `vaults` is too short to time through the seam, looped inside a
//! library of its own. `crypto-seam/bench-small.sh vaults <scratch folder>`.
use vulti_core::vaults::{normalize_vault_name, qr_with_route, qr_with_vault, split_qr_route};
use vulti_core::Error;

fn n(r: Result<usize, Error>) -> u64 {
    match r {
        Ok(n) => n as u64,
        Err(Error::Malformed) => 1001,
        Err(Error::BadVaultName) => 1005,
        Err(_) => panic!("another error"),
    }
}

/// The Blood loop is given its text once: Rust's need not check it each time.
fn str(b: &[u8]) -> &str {
    // SAFETY: all the inputs below are UTF-8.
    unsafe { std::str::from_utf8_unchecked(b) }
}

fn main() {
    let normal = |b: &[u8]| n(normalize_vault_name(str(b)).map(|s| s.len()));
    let split = |b: &[u8]| n(split_qr_route(str(b)).map(|(o, n, r)| o.len() + n.len() + r.map_or(0, |r| r.len())));
    let part = |b: &[u8]| -> [String; 3] { let mut l = str(b).split('\n').map(str::to_owned); std::array::from_fn(|_| l.next().unwrap_or_default()) };
    let offer = "VULTI1".to_owned() + &"0123456789ABCDEF".repeat(8);
    let route = "device.tail1234.ts.net:7001";
    let three = format!("{offer}\nmy vault\n{route}").into_bytes();
    let [o, v, r] = part(&three);
    let with_route = qr_with_route(&offer, "my vault", route).unwrap().into_bytes();
    let linked = [&b"https://vulti.org/c#"[..], &with_route].concat();
    let without = qr_with_vault(&offer, "my vault").unwrap().into_bytes();
    vc_kit::small("vaults", &[
        ("normalize, 4 letters", 1, b"main".to_vec(), &normal),
        ("normalize, 2 words", 1, b" My  Vault ".to_vec(), &normal),
        ("normalize, 60 letters", 1, "Holiday home ".repeat(5)[..60].as_bytes().to_vec(), &normal),
        ("normalize, not ASCII", 1, "Ferien Häuschen ΟΔΟΣ".into(), &normal),
        ("normalize, refused", 1, b"a\x07b".to_vec(), &normal),
        ("split_qr", 2, without, &split),
        ("split_qr with a route", 2, with_route, &split),
        ("split_qr with a route, linked", 2, linked, &split),
        ("qr_with_vault", 3, three.clone(), &|_| n(qr_with_vault(std::hint::black_box(&o), &v).map(|s| s.len()))),
        ("qr_with_route", 4, three, &|_| n(qr_with_route(std::hint::black_box(&o), &v, &r).map(|s| s.len()))),
        ("hex of 32 bytes", 5, vec![0x5a; 32], &|b| vc_kit::hex(b).len() as u64),
    ]);
}

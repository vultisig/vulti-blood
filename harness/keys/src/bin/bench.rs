//! Speed of blood/keys beside the Rust it would replace: the crates called
//! directly, and crypto-seam's library (handles and all) when it is built.
//! Every side does the whole of one operation as a module would ask for it:
//! the key from its hex, the operation, the key released. Median of 15 runs,
//! each run timing the sides back to back.
use std::hint::black_box;
use std::time::Instant;
use vk_keys::seam::Seam;
use vk_keys::{blood, rust};

const KEY_HEX: &[u8] = b"808182838485868788898a8b8c8d8e8f909192939495969798999a9b9c9d9e9f";

fn time(iters: u32, mut f: impl FnMut()) -> f64 {
    let t = Instant::now();
    for _ in 0..iters {
        f();
    }
    t.elapsed().as_nanos() as f64 / iters as f64
}

fn median(mut v: Vec<f64>) -> f64 {
    v.sort_by(|a, b| a.partial_cmp(b).unwrap());
    v[v.len() / 2]
}

fn show(ns: f64) -> String {
    if ns >= 1e6 { format!("{:.1} ms", ns / 1e6) } else if ns >= 1e4 { format!("{:.1} µs", ns / 1e3) } else { format!("{ns:.0} ns") }
}

fn row(name: &str, iters: u32, seam: Option<&Seam>, mut b: impl FnMut(), mut r: impl FnMut(), mut s: impl FnMut(&Seam)) {
    let (mut tb, mut tr, mut ts) = (Vec::new(), Vec::new(), Vec::new());
    for _ in 0..15 {
        tb.push(time(iters, &mut b));
        tr.push(time(iters, &mut r));
        if let Some(x) = seam {
            ts.push(time(iters, || s(x)));
        }
    }
    let (mb, mr) = (median(tb), median(tr));
    let ms = if ts.is_empty() { None } else { Some(median(ts)) };
    println!(
        "| {name} | {} | {} | {} | {:.2} | {} |",
        show(mb),
        show(mr),
        ms.map_or("—".into(), show),
        mb / mr,
        ms.map_or("—".into(), |m| format!("{:.2}", mb / m))
    );
}

fn main() {
    let seam = Seam::load();
    let seam = seam.as_ref();
    let key = rust::key_of(KEY_HEX);
    let seed = [7u8; 24];
    if let Some(s) = seam {
        s.seed(&[]);
    }
    println!("| Operation | Blood | Rust crates | Rust seam | Blood / crates | Blood / seam |");
    println!("|---|---|---|---|---|---|");
    let mut out = [0u8; 64];
    let mut o2 = [0u8; 64];
    row("hex to key to hex", 200_000, seam,
        || { black_box(blood::hex_round(black_box(KEY_HEX), &mut out)); },
        || { black_box(rust::hex_round(black_box(KEY_HEX))); },
        |s| { black_box(s.hex_round(black_box(KEY_HEX), &mut o2)); });
    let data = [3u8; 64];
    let mut tag = [0u8; 32];
    let mut t2 = [0u8; 32];
    row("HMAC-SHA256, 64 B", 200_000, seam,
        || { black_box(blood::hmac(KEY_HEX, black_box(&data), &mut tag)); },
        || { black_box(rust::hmac(&rust::key_of(KEY_HEX), black_box(&data))); },
        |s| { black_box(s.hmac(KEY_HEX, black_box(&data), &mut t2)); });
    let shared = [9u8; 32];
    row("HKDF tag (32 B out)", 200_000, seam,
        || { black_box(blood::hkdf_tag(black_box(&shared), b"a label", &mut tag)); },
        || { black_box(rust::hkdf32(black_box(&shared), b"a label")); },
        |s| { black_box(s.hkdf_tag(black_box(&shared), b"a label", &mut t2)); });
    row("HKDF key, then HMAC 64 B", 200_000, seam,
        || { black_box(blood::hkdf_key_hmac(black_box(&shared), b"a label", &data, &mut tag)); },
        || { black_box(rust::hmac(&rust::hkdf32(black_box(&shared), b"a label"), &data)); },
        |s| { black_box(s.hkdf_key_hmac(black_box(&shared), b"a label", &data, &mut t2)); });
    let mut rnd = [0u8; 32];
    let mut rnd2 = [0u8; 32];
    row("32 random bytes (system)", 200_000, seam,
        || { black_box(blood::random(&mut rnd)); },
        || {},
        |s| { black_box(s.random(&mut rnd2)); });
    row("new file key as hex (system)", 200_000, seam,
        || { black_box(blood::file_key_hex(&mut out)); },
        || {},
        |s| { black_box(s.file_key_hex(&mut o2)); });
    for (n, iters) in [(64usize, 100_000u32), (1024, 50_000), (65536, 2_000), (1 << 20, 100)] {
        let plain = vec![5u8; n];
        let mut sb = vec![0u8; n + 40];
        let mut sr = vec![0u8; n + 40];
        let mut ss = vec![0u8; n + 40];
        let label = if n >= 1 << 20 { "1 MiB".to_string() } else if n >= 1024 { format!("{} KiB", n / 1024) } else { format!("{n} B") };
        // The nonce from the system on Blood's side and the seam's; the
        // crates' side takes it from a stream (it has no generator of its own).
        row(&format!("seal {label} (system nonce)"), iters, seam,
            || { black_box(blood::seal(KEY_HEX, b"aad", black_box(&plain), &mut sb)); },
            || { black_box(rust::seal(&rust::key_of(KEY_HEX), &mut rust::Stream::new(&seed), b"aad", black_box(&plain), &mut sr)); },
            |s| { black_box(s.seal(KEY_HEX, b"aad", black_box(&plain), &mut ss)); });
        rust::seal(&key, &mut rust::Stream::new(&seed), b"aad", &plain, &mut sr);
        let mut pb = vec![0u8; n];
        let mut pr = vec![0u8; n];
        let mut ps = vec![0u8; n];
        row(&format!("open {label}"), iters, seam,
            || { black_box(blood::open(KEY_HEX, b"aad", black_box(&sr), &mut pb)); },
            || { black_box(rust::open(&rust::key_of(KEY_HEX), b"aad", black_box(&sr), &mut pr)); },
            |s| { black_box(s.open(KEY_HEX, b"aad", black_box(&sr), &mut ps)); });
    }
    let salt = [1u8; 16];
    let mut k = [0u8; 32];
    row("PBKDF2, 2^10 iterations", 2_000, None,
        || { black_box(blood::stretch(b"correct horse battery staple", &salt, 10, &mut k)); },
        || { black_box(rust::stretch(b"correct horse battery staple", &salt, 10)); },
        |_| {});
    row("PBKDF2, 2^20 (an emergency key)", 3, None,
        || { black_box(blood::stretch(b"correct horse battery staple", &salt, 20, &mut k)); },
        || { black_box(rust::stretch(b"correct horse battery staple", &salt, 20)); },
        |_| {});
}

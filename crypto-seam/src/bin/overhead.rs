//! What a call over the boundary costs: `cargo run --release -p vc-crypto
//! --features test-mode --bin overhead`. The median of 9 runs of 1,000,000
//! calls, of the cheapest function and of the cheapest with a handle.

use std::hint::black_box;
use std::time::Instant;
use vulti_crypto::*;

fn median(name: &str, mut f: impl FnMut() -> i64) {
    let mut runs: Vec<f64> = (0..9)
        .map(|_| {
            let t = Instant::now();
            for _ in 0..1_000_000 {
                black_box(f());
            }
            t.elapsed().as_nanos() as f64 / 1e6
        })
        .collect();
    runs.sort_by(f64::total_cmp);
    println!("{name}: {:.2} ns a call (fastest {:.2}, slowest {:.2})", runs[4], runs[0], runs[8]);
}

fn main() {
    // Through pointers, as a library's caller has them: nothing is inlined.
    let version: extern "C" fn() -> i64 = black_box(vc_version);
    let update: unsafe extern "C" fn(u64, *const u8, usize) -> i64 = black_box(vc_sha256_update);
    let release: extern "C" fn(u64) -> i64 = black_box(vc_release);
    let new: extern "C" fn() -> i64 = black_box(vc_sha256_new);
    median("vc_version, nothing done", || version());
    median("vc_release of no handle, the lock and a lookup", || release(0));
    let h = vc_sha256_new() as u64;
    median("vc_sha256_update of no bytes, a handle looked up and held", || unsafe { update(h, std::ptr::null(), 0) });
    median("vc_sha256_new and vc_release, a handle made and wiped", || release(new() as u64));
}

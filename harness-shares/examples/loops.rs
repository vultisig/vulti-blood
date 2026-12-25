//! The small operations of group.rs, timed inside each language
//! (harness-shares/loops.sh builds and runs it). 4,096 different inputs a
//! batch, the same for both; the answers must agree.
use std::hint::black_box;
use std::time::Instant;
use vsh_shares::*;

extern "C" {
    fn vsh_loop384(op: i64, a: *const u8, al: usize, p: *const u8, pl: usize, o: *mut u8, ol: usize) -> i64;
    fn vsh_loop256(op: i64, a: *const u8, al: usize, p: *const u8, pl: usize, o: *mut u8, ol: usize) -> i64;
    fn vsh_looped(op: i64, a: *const u8, al: usize, p: *const u8, pl: usize, o: *mut u8, ol: usize) -> i64;
}

const N: usize = 4096;
const BATCHES: usize = 31;

fn main() {
    println!("{:<30} {:>10} {:>10} {:>7}", "operation", "Blood ns", "Rust ns", "ratio");
    for (c, f) in [(384i64, vsh_loop384 as unsafe extern "C" fn(_, _, _, _, _, _, _) -> _), (256, vsh_loop256), (25519, vsh_looped)] {
        let mut r = Rng::new(c as u64);
        let mut a = r.bytes(64 * N);
        for (i, x) in a.chunks_exact_mut(64).enumerate() {
            if c == 25519 { x[31] &= 0x0f } else { x[0] &= 0x7f }
            // Three ids that differ, for check_ids.
            x[1] = (i % 85) as u8 + 1; x[2] = x[1] + 85;
            if c == 25519 { x[0] = x[2] + 1 } else { x[0] = 1 + (x[0] & 0x3f); x[1] = 65 + (i % 85) as u8; x[2] = x[1] + 85 }
        }
        let n = if c == 384 { 48 } else { 32 };
        let points: Vec<u8> = a.chunks_exact(64).flat_map(|x| rust::group(c, 6, &x[..n], &[]).unwrap()).collect();
        for (op, name) in ["random_scalar", "scalar from bytes", "hash_to_scalar", "lagrange_at_zero", "point decode, encode", "k G, encode", "check_ids"].iter().enumerate() {
            let m = if op == 4 || op == 5 { 256 } else { N };
            let (a, p) = (&a[..64 * m], &points[..points.len() / N * m]);
            let (mut x, mut y) = ([0u8; 64], [0u8; 64]);
            let (mut tx, mut ty) = (vec![], vec![]);
            for _ in 0..BATCHES {
                let (a, p) = (black_box(a), black_box(p));
                let t = Instant::now();
                let ok = unsafe { f(op as i64, a.as_ptr(), a.len(), p.as_ptr(), p.len(), x.as_mut_ptr(), 64) };
                tx.push(t.elapsed().as_secs_f64() * 1e9 / m as f64);
                assert_eq!((ok, blood::last_trap()), (1, 0), "{c} {name}");
                let t = Instant::now();
                rust::looped(c, op as i64, a, p, &mut y);
                ty.push(t.elapsed().as_secs_f64() * 1e9 / m as f64);
            }
            assert_eq!(black_box(x), black_box(y), "{c} {name}");
            assert!(x != [0; 64], "{c} {name}: nothing computed");
            tx.sort_by(f64::total_cmp);
            ty.sort_by(f64::total_cmp);
            let (x, y) = (tx[BATCHES / 2], ty[BATCHES / 2]);
            println!("{:<30} {x:>10.1} {y:>10.1} {:>7.2}", format!("{c} {name}"), x / y);
        }
    }
}

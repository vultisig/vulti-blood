//! Every public operation of `genpass` beside vulti-core's: see
//! vb_kit::speed. The Rust leaves the wiping of a password to its caller, so
//! this one does it, as the Blood's `Secret` must be wiped.
use std::hint::black_box;
use vb_genpass::Supplied;
use vb_kit::speed::{blood, lib, many, row};
use vulti_core::genpass::{self, PasswordStyle};
use zeroize::Zeroizing;

type Op = unsafe extern "C" fn(i64, u64, u64, u64, u64, *const u8, usize, *mut u8, usize) -> u64;

fn main() {
    let l = lib("genpass");
    let f: Op = unsafe { l.sym("vbb_genpass").unwrap() };
    let random = vb_kit::Rng::new(7).bytes(64);
    let call = |op, s: PasswordStyle, x: f64, n| {
        let on = s.digits as u64 | (s.special as u64) << 1;
        blood(|ns, len| unsafe { f(op, n, s.words as u64, on, x.to_bits(), random.as_ptr(), random.len(), ns, len) })
    };
    let plain = PasswordStyle { words: 5, digits: false, special: false };
    let longest = PasswordStyle { words: 10, ..PasswordStyle::default() };
    for (what, s) in [("the default", PasswordStyle::default()), ("5 bare words", plain), ("10 words", longest)] {
        row(&format!("password_bits, {what}"), &|n| call(1, s, 0.0, n), &|n| many(n, || genpass::password_bits(black_box(s)) as u64));
        row(&format!("crack_times, {what}"), &|n| call(2, s, 0.0, n), &|n| {
            let (mut sum, t) = (0u64, std::time::Instant::now());
            for _ in 0..n {
                let c = genpass::crack_times(black_box(s));
                sum = sum.wrapping_add(black_box(c.careless_secs.to_bits() ^ c.proper_secs.to_bits()));
            }
            (sum, t.elapsed().as_nanos() as u64)
        });
        row(&format!("strength_line, {what}"), &|n| call(3, s, 0.0, n), &|n| many(n, || genpass::strength_line(black_box(s)).len() as u64));
        row(&format!("generate_password, {what}"), &|n| call(5, s, 0.0, n), &|n| {
            many(n, || Zeroizing::new(genpass::generate_password(black_box(s), &mut Supplied::new(&random)).unwrap()).len() as u64)
        });
        row(&format!("generate_password, {what}, the system's random"), &|n| call(6, s, 0.0, n), &|n| {
            many(n, || Zeroizing::new(genpass::generate_password(black_box(s), &mut vulti_core::rng::OsRng).unwrap()).len().min(1) as u64)
        });
    }
    for secs in [0.5, 45.0, 36_000.0, 86_400.0 * 200.0, 86_400.0 * 365.25 * 11_437.0, 86_400.0 * 365.25 * 4_790_000.0, 86_400.0 * 365.25 * 23e9, 1e30] {
        row(&format!("human_duration: {}", genpass::human_duration(secs)), &|n| call(4, plain, secs, n), &|n| many(n, || genpass::human_duration(black_box(secs)).len() as u64));
    }
}

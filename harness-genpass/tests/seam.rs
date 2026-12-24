//! The seam's own rules (PORTING.md) on both libraries.

use vb_genpass::seam_c::Fns;
use vb_genpass::{gen, BloodSeam, RustRef, Genpass};
use vb_kit::{Rng, VB_NONE, VB_TOO_SMALL};

fn rules(name: &str, call: &dyn Fn(&vb_genpass::Case, *mut u8, usize) -> i32) {
    let mut sized = 0;
    for c in gen::random_cases(77, 3_000).iter().chain(&gen::cases()[..200]) {
        let mut buf = [0xA5u8; 128];
        match RustRef.run(c) {
            Some(want) => {
                let n = want.len();
                sized += 1;
                // Exactly enough, and not a byte past it.
                assert_eq!(call(c, buf.as_mut_ptr(), n), n as i32, "{name}: {}", c.op());
                assert!(buf[..n] == want[..] && buf[n..].iter().all(|b| *b == 0xA5), "{name}: {}", c.op());
                // One short, and none: nothing written.
                buf = [0xA5; 128];
                assert_eq!(call(c, buf.as_mut_ptr(), n - 1), VB_TOO_SMALL, "{name}: {}", c.op());
                assert_eq!(call(c, std::ptr::null_mut(), 0), VB_TOO_SMALL, "{name}: {}", c.op());
            }
            // No result wins over no room.
            None => {
                assert_eq!(call(c, buf.as_mut_ptr(), 128), VB_NONE, "{name}: {}", c.op());
                assert_eq!(call(c, std::ptr::null_mut(), 0), VB_NONE, "{name}: {}", c.op());
            }
        }
        assert!(buf.iter().all(|b| *b == 0xA5) || RustRef.run(c).is_none(), "{name}: written on too small");
    }
    println!("{name}: {sized} results at exact size, one byte short and no room");
}

#[test]
fn rust_keeps_the_rules() {
    rules("Rust", &|c, out, cap| unsafe { Fns::RUST.call(c, out, cap) });
}

#[test]
fn blood_keeps_the_rules() {
    let Some(b) = BloodSeam::load_or_skip() else { return };
    b.lib.enter_thread();
    rules("Blood", &|c, out, cap| {
        let r = unsafe { b.fns.call(c, out, cap) };
        assert_eq!(b.take_trap(), None);
        r
    });
}

/// Eight threads at once give the answers one gives.
#[test]
fn blood_on_many_threads() {
    if BloodSeam::load_or_skip().is_none() {
        return;
    }
    std::thread::scope(|s| {
        for t in 0..8 {
            s.spawn(move || {
                let b = BloodSeam::load_or_skip().unwrap();
                for c in gen::random_cases(Rng::new(t).next_u64(), 1_000) {
                    assert_eq!(b.run(&c), RustRef.run(&c));
                }
                assert_eq!(b.lib.traps(), 0);
            });
        }
    });
}

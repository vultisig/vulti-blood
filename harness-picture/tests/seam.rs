//! The seam's own rules, on both sides: an exact fit succeeds, a byte less
//! is VB_TOO_SMALL with nothing written, and no result wins over that.

use vb_kit::{VB_NONE, VB_TOO_SMALL};
use vb_picture::api::{Blood, Case, Fns, Seam, OPS};
use vb_picture::gen;

fn check(who: &str, call: &dyn Fn(&Case, *mut u8, usize) -> i32) {
    let cases = gen::vector_cases();
    let mut seen = [(false, false); OPS.len()];
    let mut buf = vec![0u8; 1 << 21];
    for c in &cases {
        let n = call(c, buf.as_mut_ptr(), buf.len());
        let name = c.name();
        if n == VB_NONE {
            if !seen[c.op].1 {
                assert_eq!(call(c, buf.as_mut_ptr(), 0), VB_NONE, "{who} {name}: none first");
                seen[c.op].1 = true;
            }
            continue;
        }
        assert!(n > 0, "{who} {name}: {n}");
        if seen[c.op].0 {
            continue;
        }
        seen[c.op].0 = true;
        let n = n as usize;
        let mut out = vec![0xA5u8; n];
        assert_eq!(call(c, out.as_mut_ptr(), n - 1), VB_TOO_SMALL, "{who} {name}: too small");
        assert!(out.iter().all(|b| *b == 0xA5), "{who} {name}: wrote on VB_TOO_SMALL");
        assert_eq!(call(c, out.as_mut_ptr(), n), n as i32, "{who} {name}: exact fit");
        assert!(out == buf[..n], "{who} {name}: the exact fit's bytes");
    }
    assert!(seen.iter().all(|s| s.0), "{who}: an operation without a result");
}

#[test]
fn the_reference_keeps_the_rules() {
    let f = Fns::reference();
    check("reference", &|c, p, n| unsafe { f.call(c, p, n) });
}

#[test]
fn blood_keeps_the_rules() {
    let Some(b) = Blood::load_or_skip() else { return };
    b.lib.enter_thread();
    check("Blood", &|c, p, n| {
        let r = unsafe { b.fns.call(c, p, n) };
        assert!(b.lib.last_trap().is_none(), "{}: {:?}", c.name(), b.lib.last_trap());
        r
    });
}

/// Several of the caller's threads at once, each call using the library's
/// task pool: the same answers.
#[test]
fn blood_serves_several_threads_at_once() {
    if Blood::load_or_skip().is_none() {
        return;
    }
    let r = &mut vb_kit::Rng::new(3);
    let img = gen::image(r, gen::Kind::Picture, 400, 300);
    let case = Case::new("whiten", vec![img], vec![gen::bits(3.0), gen::bits(0.7)]);
    let want = vb_picture::api::Direct.run(&case);
    std::thread::scope(|s| {
        for _ in 0..6 {
            s.spawn(|| {
                let b = Blood::load_or_skip().unwrap();
                for _ in 0..20 {
                    assert!(b.run(&case) == want);
                    assert!(b.lib.take_trap().is_none());
                }
            });
        }
    });
}

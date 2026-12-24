//! The seam's own rules on both sides, that Blood's answers do not depend
//! on the caller's threads, and what the header's (*) stand for.

use std::panic::{catch_unwind, AssertUnwindSafe};
use vb_kit::{VB_NONE, VB_TOO_SMALL};
use vb_picture_key::api::{Blood, Case, Direct, Fns, Seam, OPS};
use vb_picture_key::gen::{self, Kind, SMALL};
use vb_picture_key::ops::too_thin;
use vb_picture_key::picture::hidden::{self, image::Gray};

fn cases() -> Vec<Case> {
    let mut r = vb_kit::Rng::new(4);
    let mut v: Vec<Case> = gen::pieces(&mut r);
    v.extend(gen::math_cases(&mut r, 9).into_iter().map(|c| c.1));
    v.push(Case::new("constants", vec![], vec![]));
    v.push(Case::new("layout", vec![], vec![16]));
    v.push(Case::new("layout", vec![], vec![17]));
    let (w, h) = (300usize, 260usize);
    let src = gen::picture(Kind::Photo, w, h, 1);
    let marked = hidden::embed_scrambled(&src, w, h, &gen::key(1), &SMALL, &hidden::BOOST[2], 0);
    let size = vec![w as u64, h as u64];
    v.push(Case::new("embed", vec![src, gen::key(1).to_vec(), gen::params(&SMALL), gen::strength(&hidden::BOOST[2])], vec![300, 260, 0]));
    v.push(Case::new("read", vec![marked.clone(), gen::params(&SMALL)], size.clone()));
    v.push(Case::new("find", vec![marked.clone()], size.clone()));
    v.push(Case::new("to_side", vec![marked.clone()], size));
    let g = Gray::from_rgba(&marked, w, h);
    v.push(Case::new("read_gray", vec![gen::image(&g), gen::params(&SMALL)], vec![]));
    let mut s = Vec::new();
    gen::stages("s", &g, 32, 1, &mut s);
    v.extend(s.into_iter().map(|c| c.1));
    v
}

fn check(who: &str, call: &dyn Fn(&Case, *mut u8, usize) -> i32) {
    let mut seen = [false; OPS.len()];
    let mut buf = vec![0u8; 1 << 24];
    let mut all = cases();
    all.push(gen::hide_case(Kind::Photo, 200, 140, 1));
    let small = vec![gen::picture(Kind::Photo, 200, 140, 1), gen::key(1).to_vec(), gen::params(&SMALL)];
    all.push(Case::new("embed_checked", small, vec![200, 140, 0]));
    for c in &all {
        let n = call(c, buf.as_mut_ptr(), buf.len());
        let name = c.name();
        if n == VB_NONE {
            assert_eq!(call(c, buf.as_mut_ptr(), 0), VB_NONE, "{who} {name}: none first");
            continue;
        }
        assert!(n > 0, "{who} {name}: {n}");
        // autocorr asks for a fixed room (the header)
        if std::mem::replace(&mut seen[c.op], true) || name == "autocorr" {
            continue;
        }
        let n = n as usize;
        let mut out = vec![0xA5u8; n];
        assert_eq!(call(c, out.as_mut_ptr(), n - 1), VB_TOO_SMALL, "{who} {name}: too small");
        assert!(out.iter().all(|b| *b == 0xA5), "{who} {name}: wrote on VB_TOO_SMALL");
        assert_eq!(call(c, out.as_mut_ptr(), n), n as i32, "{who} {name}: exact fit");
        assert!(out == buf[..n], "{who} {name}: the exact fit's bytes");
    }
    let without: Vec<_> = OPS.iter().zip(seen).filter(|(_, s)| !s).map(|(o, _)| o.0).collect();
    assert!(without.is_empty(), "{who}: no result for {without:?}");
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

/// Several of the caller's threads at once: the same answers.
#[test]
fn blood_serves_several_threads_at_once() {
    if Blood::load_or_skip().is_none() {
        return;
    }
    let cases = cases();
    let want: Vec<_> = cases.iter().map(|c| Direct.run(c)).collect();
    std::thread::scope(|s| {
        for _ in 0..4 {
            s.spawn(|| {
                let b = Blood::load_or_skip().unwrap();
                for (c, w) in cases.iter().zip(&want) {
                    assert!(b.run(c) == *w, "{}", c.name());
                    assert!(b.lib.take_trap().is_none());
                }
            });
        }
    });
}

/// What Blood hides, Blood reads, with no Rust in between: at every step
/// and scramble. And what the reference hides Blood reads, and the reverse.
#[test]
fn blood_reads_what_blood_hides() {
    let Some(b) = Blood::load_or_skip() else { return };
    let (w, h) = (480usize, 400usize);
    let p = gen::params(&SMALL);
    for i in 0..16u64 {
        let (step, scramble) = ((i % 8) as usize, i / 2 % 4);
        let k = gen::key(900 + i);
        let src = gen::picture(if i % 3 == 0 { Kind::Gallery(i as usize) } else { Kind::Photo }, w, h, i);
        let hide = Case::new(
            "embed",
            vec![src, k.to_vec(), p.clone(), gen::strength(&hidden::BOOST[step])],
            vec![w as u64, h as u64, scramble],
        );
        let marked = b.run(&hide).into_bytes().expect("embeds");
        let read = Case::new("read", vec![marked, p.clone()], vec![w as u64, h as u64]);
        let got = b.run(&read).into_bytes().expect("an answer");
        assert!(b.lib.take_trap().is_none());
        assert!(got.len() == 28 && got[4..20] == k, "case {i} (step {step}, scramble {scramble}) does not read back");
        assert!(Direct.run(&read).bytes() == Some(&got[..]), "case {i}: the reference reads otherwise");
    }
}

/// (*) of `read`: these sizes, and only these, make the Rust panic.
#[test]
fn the_reference_panics_on_a_thin_picture() {
    let hook = std::panic::take_hook();
    std::panic::set_hook(Box::new(|_| {}));
    let panics = |w: usize, h: usize| {
        catch_unwind(AssertUnwindSafe(|| drop(hidden::read_gray(&Gray::new(w, h, 0.5), &SMALL)))).is_err()
    };
    let sizes = [
        (1, 1), (1, 1024), (1, 1025), (1025, 1), (1, 2048), (2, 2048), (1, 4000), (2, 2730), (2, 2731), (2, 2800),
        (3, 4096), (3, 4097), (16, 16384), (16, 21845), (16, 21846), (21846, 16), (16, 40000),
    ];
    let wrong: Vec<_> = sizes.iter().filter(|(w, h)| panics(*w, *h) != too_thin(*w as u64, *h as u64)).collect();
    // `find`, which the app calls, checks only that both sides are 16.
    let (w, h) = (16, 21846);
    let found = catch_unwind(|| hidden::find(&vec![128; 4 * w * h], w, h).is_some());
    let hid = catch_unwind(|| hidden::hide(&vec![128; 4 * w * h], w, h, &gen::key(1)).is_some());
    std::panic::set_hook(hook);
    assert!(wrong.is_empty(), "{wrong:?}");
    assert!(found.is_err(), "find on 16 x 21846");
    assert!(hid.is_err(), "hide on 16 x 21846");
}

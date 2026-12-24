//! What the seam refuses because the Rust panics on it (the header's (*)):
//! the panic itself, so the refusal can go when the Rust is fixed. Panics
//! are the test's to catch, so their messages in the output are expected.

use std::panic::catch_unwind;
use vb_picture_gallery::picture::hidden::attack::{self, Printer};
use vb_picture_gallery::picture::hidden::{gallery, image::Gray};

fn panics(what: &str, f: impl FnOnce() -> usize + std::panic::UnwindSafe) {
    let r = catch_unwind(f);
    assert!(r.is_err(), "{what}: no panic, {r:?} values");
}

fn grey(w: usize, h: usize) -> Gray {
    Gray::new(w, h, 0.5)
}

#[test]
fn a_picture_without_pixels() {
    for i in 0..gallery::GALLERY {
        for (w, h) in [(0, 0), (0, 4), (4, 0)] {
            let r = catch_unwind(|| gallery::gallery(i, w, h).len());
            println!("gallery({i}, {w}, {h}): {}", if r.is_err() { "panics" } else { "empty" });
        }
    }
}

#[test]
fn an_image_one_pixel_wide_or_high() {
    panics("shrink 1x9", || attack::shrink(&grey(1, 9), 5).px.len());
    panics("shrink 9x1", || attack::shrink(&grey(9, 1), 5).px.len());
    panics("screenshot 1x9", || attack::screenshot(&grey(1, 9)).px.len());
    panics("print_photo 9x1", || attack::print_photo(&grey(9, 1), Printer::Inkjet, 50.0, 0.2, 4.0, 1).px.len());
}

#[test]
fn a_screenshot_of_a_very_wide_image() {
    assert_eq!(attack::screenshot(&grey(4680, 2)).px.len(), 1170 * 2532);
    panics("screenshot 4681x2", || attack::screenshot(&grey(4681, 2)).px.len());
}

#[test]
fn a_photo_of_no_size() {
    for span in [0.0, 0.5, f32::NAN, -3.0] {
        panics("print_photo span", move || attack::print_photo(&grey(9, 9), Printer::Laser, span, 0.2, 4.0, 1).px.len());
    }
}

#[test]
fn a_photo_with_the_horizon_in_it() {
    let mut n = 0;
    for tilt in [2.0, 2.5, 4.0, 5.0, 8.0, 10.0] {
        for span in [10.0, 20.0, 40.0, 50.0, 64.0, 100.0] {
            let r = catch_unwind(|| attack::print_photo(&grey(9, 9), Printer::Laser, span, tilt, 0.0, 1).px.len());
            if r.is_err() {
                println!("print_photo of 9x9, span {span}, tilt {tilt}, no turn: panics");
                n += 1;
            }
        }
    }
    println!("{n} of 36 panic");
    assert!(n > 0);
}

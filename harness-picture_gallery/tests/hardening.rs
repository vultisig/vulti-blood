//! What was refused at the seam because the Rust panicked on it, and what
//! the hardening changed (blood/picture_gallery/HARDENING.md): the results
//! themselves, on both sides.

use vb_kit::{f32s_of, Out};
use vb_picture_gallery::api::{Blood, Case, Direct, Seam};
use vb_picture_gallery::gen::{self, bits, Kind};
use vb_picture_gallery::picture::hidden::gallery;

/// `check` on the reference, then on Blood.
fn both(check: impl Fn(&str, &dyn Fn(&Case) -> Out)) {
    check("the reference", &|c| Direct.run(c));
    let Some(blood) = Blood::load_or_skip() else { return };
    check("Blood", &|c| {
        let out = blood.run(c);
        assert!(blood.lib.take_trap().is_none(), "{c:?}");
        out
    });
}

fn sides(out: &Out) -> (u32, u32) {
    let b = out.bytes().expect("a result");
    (u32::from_le_bytes(b[..4].try_into().unwrap()), u32::from_le_bytes(b[4..8].try_into().unwrap()))
}

fn picture(w: usize, h: usize) -> Vec<u8> {
    gen::image(&mut vb_kit::Rng::new(9), Kind::Picture, w, h)
}

#[test]
fn a_picture_of_no_size_is_none_and_any_index_has_one() {
    both(|who, run| {
        for i in 0..48 {
            for (w, h) in [(0, 0), (0, 4), (4, 0), (8193, 1), (u64::MAX, u64::MAX)] {
                assert_eq!(run(&Case::new("gallery", vec![], vec![i, w, h])), Out::None, "{who} {i} {w}x{h}");
            }
        }
        for i in [u64::MAX, 1 << 32, 48] {
            let out = run(&Case::new("gallery", vec![], vec![i, 5, 3]));
            assert_eq!(out.bytes().expect("a picture").len(), 60, "{who} {i}");
        }
    });
}

#[test]
fn every_damage_takes_any_picture() {
    both(|who, run| {
        for (w, h) in [(1, 9), (9, 1), (1, 1), (0, 0), (0, 7), (7, 0), (4681, 2)] {
            let img = picture(w, h);
            let shot = run(&Case::new("screenshot", vec![img.clone()], vec![]));
            assert_eq!(sides(&shot), (1170, 2532), "{who} {w}x{h}");
            for i in 0..8 {
                let out = run(&Case::new("suite", vec![img.clone()], vec![i]));
                assert!(out.bytes().is_some(), "{who} {w}x{h}, damage {i}");
            }
        }
    });
}

#[test]
fn a_photo_is_held_to_what_a_camera_can_do() {
    both(|who, run| {
        let photo = |span: f32, tilt: f32| {
            run(&Case::new("print_photo", vec![picture(9, 9)], vec![1, bits(span), bits(tilt), 0, 1]))
        };
        for span in [0.0, 0.5, -3.0, f32::NAN, f32::NEG_INFINITY] {
            assert!(photo(span, 0.2) == photo(1.0, 0.2), "{who} {span}");
        }
        for tilt in [2.0, 1e30, f32::INFINITY] {
            assert!(photo(64.0, tilt) == photo(64.0, 1.0), "{who} {tilt}");
            assert!(photo(64.0, -tilt) == photo(64.0, -1.0), "{who} -{tilt}");
        }
        assert!(photo(64.0, f32::NAN) == photo(64.0, 0.0), "{who}");
        let seen = f32s_of(&photo(64.0, 9.0).bytes().unwrap()[8..]).unwrap();
        assert!(seen.iter().all(|v| (0.0..=1.0).contains(v)), "{who}");
    });
}

/// The largest photo there is, 12288 x 9830: 483 MB, and several times that
/// in memory, so only with `VB_LARGE=1`.
#[test]
fn a_photo_from_any_distance_is_bounded() {
    if std::env::var("VB_LARGE").as_deref() != Ok("1") {
        println!("not run: VB_LARGE=1");
        return;
    }
    let digests = std::cell::RefCell::new(vec![]);
    both(|who, run| {
        let img = picture(9, 9);
        let out = run(&Case::new("print_photo", vec![img], vec![0, bits(f32::INFINITY), bits(0.2), bits(4.0), 1]));
        assert_eq!(sides(&out), (12288, 9830), "{who}");
        digests.borrow_mut().push(vb_picture_gallery::vectors::digest(out.bytes().unwrap()));
    });
    assert!(digests.borrow().windows(2).all(|d| d[0] == d[1]));
}

/// The optimiser used to choose which sine was called; now every build of
/// the reference, this one too, draws the pictures Vulti's own test names.
#[test]
fn every_build_draws_the_same_pictures() {
    use vb_picture_gallery::vectors::digest;
    both(|who, run| {
        let mut all = vec![];
        for i in 0..gallery::GALLERY as u64 {
            all.extend_from_slice(run(&Case::new("gallery", vec![], vec![i, 160, 120])).bytes().unwrap());
        }
        println!("{who}: {:x?}", digest(&all));
        assert_eq!(digest(&all), PICTURES, "{who}");
    });
}

const PICTURES: [u64; 2] = [0x87ad5a24de965193, 0x2e3bf0b48342d083];

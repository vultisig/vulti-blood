//! vulti-core at the pin draws the same gallery as the copy of its files
//! here does (attack.rs is not public there), whatever this is built as.

use vb_picture_gallery::picture::hidden::gallery;

#[test]
fn vulti_core_draws_the_same_pictures() {
    let mut differ = Vec::new();
    for i in 0..gallery::GALLERY {
        assert_eq!(vulti_core::emergency::gallery_style(i), gallery::name_of(i));
        for (w, h) in [(1, 1), (160, 120), (90, 200), (640, 480)] {
            if vulti_core::emergency::gallery_picture(i, w, h) != gallery::gallery(i, w, h) {
                differ.push((i, w, h));
            }
        }
    }
    assert!(differ.is_empty(), "{} pictures differ: {differ:?}", differ.len());
}

/// What an app calls for a picture of the user's own. At 336499a3 it
/// panicked for 21846 x 16 and every shape longer: 16 lines shrink to under
/// two in a screenshot of it.
#[test]
#[cfg_attr(debug_assertions, ignore = "takes minutes without the optimiser")]
fn a_very_long_picture_of_the_users_own_is_answered() {
    let key = vulti_core::emergency::HiddenKey::from_bytes(&[7; 16]).expect("a key");
    for (w, h) in [(4096, 16), (21846, 16), (16, 40000)] {
        let t = std::time::Instant::now();
        assert!(key.hide(&vec![128; 4 * w * h], w, h).is_none(), "{w}x{h}");
        println!("hide of {w}x{h}: {:.1} s", t.elapsed().as_secs_f64());
    }
}

/// How far each picture moved from what vulti-core drew at 336499a3, at a
/// thumbnail's size and, with `VB_LARGE=1`, at the app's own: everywhere but
/// where trees moved. (At the app's size the old noise was up to an eighth
/// too strong, which grew with the picture: issue 4 of HARDENING.md.)
#[test]
#[cfg_attr(not(target_os = "macos"), ignore = "the bound is of the Mac's libm, in Rust before against Rust now; no Blood in it")]
fn how_far_the_pictures_moved() {
    let large = std::env::var("VB_LARGE").as_deref() == Ok("1");
    let sizes: &[(usize, usize, f64)] = if large { &[(320, 240, 0.1), (2048, 1536, 2.0)] } else { &[(320, 240, 0.1)] };
    for (w, h, most) in sizes {
        let mut worst = (0.0, 0);
        for i in 0..gallery::GALLERY {
            let was = vulti_core_before::emergency::gallery_picture(i, *w, *h);
            let now = vulti_core::emergency::gallery_picture(i, *w, *h);
            let d = was.iter().zip(&now).map(|(a, b)| a.abs_diff(*b) as f64);
            let (mut sum, mut bytes, mut max) = (0.0, 0, 0.0f64);
            for d in d {
                sum += d * d;
                bytes += (d > 0.0) as usize;
                max = max.max(d);
            }
            let rms = (sum / was.len() as f64).sqrt();
            let trees = i % 12 == 8 || i == 18;
            println!("{w}x{h} {i:2} {:14} rms {rms:.4}, {bytes} bytes, at most {max}{}", gallery::name_of(i), if trees { " (trees moved)" } else { "" });
            if !trees && rms > worst.0 {
                worst = (rms, i);
            }
        }
        println!("{w}x{h}: at most {:.4} levels rms, picture {}, but for the five whose trees moved", worst.0, worst.1);
        assert!(worst.0 < *most, "{worst:?}");
    }
}

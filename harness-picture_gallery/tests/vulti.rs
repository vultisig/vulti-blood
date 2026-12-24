//! vulti-core at the pin draws the same gallery as the copy of its files
//! here does. Worth checking: the pictures depend on how the compiler
//! pairs a sine with a cosine (tests/math.rs), which building the same
//! source in another crate could change. (attack.rs is not public there.)

use vb_picture_gallery::picture::hidden::gallery;

#[test]
fn vulti_core_draws_the_same_pictures() {
    if !vb_picture_gallery::reference_is_optimised() {
        return;
    }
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

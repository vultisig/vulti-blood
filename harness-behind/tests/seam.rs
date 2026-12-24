//! The seam's own rules (seam/behind.h), on both sides: an exact fit
//! succeeds, one byte less is VB_TOO_SMALL with nothing written, VB_NONE
//! wins, and an empty input may be a null pointer.

use std::ptr::null;
use vb_behind::{frames::*, gen, reference::behind::DeviceBehind, Seam};

fn rules(s: &Seam) {
    let d = DeviceBehind { id: 2, name: "Pixel".into(), last_seen: 7, missing: 3, oldest_missing: 8 };
    let b = write_behind(&[d]);
    let call = |b: &[u8], me: u64, roster: &[u8], out: &mut [u8]| unsafe {
        (s.unseen)(b.as_ptr(), b.len(), me, roster.as_ptr(), roster.len(), gen::NOW, out.as_mut_ptr(), out.len())
    };
    let mut out = vec![9u8; b.len()];
    assert_eq!(call(&b, 1, &[1, 2], &mut out), b.len() as i32);
    assert_eq!(out, b);
    let mut out = vec![9u8; b.len() - 1];
    assert_eq!(call(&b, 1, &[1, 2], &mut out), -2);
    assert!(out.iter().all(|&x| x == 9), "nothing written");
    assert_eq!(call(&b[1..], 1, &[1, 2], &mut []), -1, "VB_NONE wins");
    assert_eq!(call(&b, 256, &[1, 2], &mut out), -1);

    let mut out = [9u8; 16];
    let n = unsafe { (s.unseen)(b.as_ptr(), b.len(), 1, null(), 0, gen::NOW, out.as_mut_ptr(), 16) };
    assert_eq!((n, &out[..5]), (4, &[0, 0, 0, 0, 9][..]), "no roster: nobody");
    assert_eq!(unsafe { (s.unseen)(null(), 0, 1, null(), 0, 0, out.as_mut_ptr(), 16) }, -1);
    assert_eq!(unsafe { (s.of_devices)(null(), 0, null(), 0, out.as_mut_ptr(), 16) }, -1);
    assert_eq!(unsafe { (s.of_entries)(null(), 0, out.as_mut_ptr(), 16) }, -1);

    let none = write_entries(&[]);
    assert_eq!(unsafe { (s.of_entries)(none.as_ptr(), none.len(), out.as_mut_ptr(), 15) }, -2);
    assert_eq!(unsafe { (s.of_entries)(none.as_ptr(), none.len(), out.as_mut_ptr(), 16) }, 16);
    assert_eq!(out, [0u8; 16]);
}

#[test]
fn the_reference_keeps_the_rules() {
    rules(&Seam::rust());
}

#[test]
fn blood_keeps_the_rules() {
    let Some(blood) = Seam::blood_or_skip() else { return };
    rules(&blood);
    assert_eq!(blood.lib.as_ref().unwrap().last_trap(), None);
}

/// Notes nested deeper than any stack would take, which serde_json skips.
#[test]
fn blood_reads_very_deep_notes_as_the_reference() {
    use vb_behind::{Behind, RustRef};
    let Some(blood) = Seam::blood_or_skip() else { return };
    for depth in [10_000, 1_000_000] {
        for close in [depth, depth - 1] {
            let notes = format!("{{\"v\":{}{},\"w\":5}}", "[".repeat(depth), "]".repeat(close));
            let e = write_entries(&[gen::entry("vulti-device-1", "D", 3, &notes)]);
            assert_eq!(blood.of_entries(&e), RustRef.of_entries(&e), "{depth} {close}");
            assert_eq!(blood.take_trap(), None);
        }
    }
}

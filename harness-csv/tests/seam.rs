//! The buffer rules of seam/csv.h, on both sides.

use vb_csv::blood::{Blood, Op};
use vb_csv::{frame, gen, reference, seam_c};
use vb_kit::{VB_NONE, VB_TOO_SMALL};

fn rules(which: usize, op: Op) {
    for input in [gen::everyday(3), frame::<&[u8]>(&[])] {
        let want = reference(which, &input).unwrap();
        let mut out = vec![0xAA; want.len()];
        let call = |out: &mut [u8]| unsafe {
            op(input.as_ptr(), input.len(), out.as_mut_ptr(), out.len())
        };
        for cap in [0, 1, want.len() - 1] {
            assert_eq!(call(&mut out[..cap]), VB_TOO_SMALL);
            assert!(out.iter().all(|b| *b == 0xAA));
        }
        // An exact fit.
        assert_eq!(call(&mut out) as usize, want.len());
        assert!(out == want);
    }
    // No result wins over too small.
    assert_eq!(
        unsafe { op([9u8].as_ptr(), 1, [0u8].as_mut_ptr(), 0) },
        VB_NONE
    );
    assert_eq!(
        unsafe { op(std::ptr::null(), 0, [0u8].as_mut_ptr(), 1) },
        VB_NONE
    );
}

#[test]
fn reference_keeps_the_buffer_rules() {
    for (i, op) in seam_c::EXPORTS.into_iter().enumerate() {
        rules(i, op);
    }
}

#[test]
fn blood_keeps_the_buffer_rules() {
    if let Some(b) = Blood::load() {
        b.lib.enter_thread();
        for (i, op) in b.ops.into_iter().enumerate() {
            rules(i, op);
            assert!(b.lib.take_trap().is_none());
        }
    }
}

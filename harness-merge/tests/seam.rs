//! The return codes of seam/merge.h, on both sides.

use vb_kit::{VB_NONE, VB_TOO_SMALL};
use vb_merge::blood::Blood;
use vb_merge::frame_entries;
use vb_merge::reference::{write, RustRef};
use vb_merge::seam_c::*;
use vb_merge::Merge;
use vulti_core::vault::Entry;

fn check(entry: Fn1, versions: Fn1, combine: Fn2) {
    let e = Entry { id: "a".into(), host: "localhost".into(), ..Entry::default() };
    let doc = write(&e);
    let mut out = vec![0xAAu8; doc.len()];
    unsafe {
        // An exact fit, one short, none.
        assert_eq!(entry(doc.as_ptr(), doc.len(), out.as_mut_ptr(), out.len()), doc.len() as i32);
        assert_eq!(out, doc);
        out.fill(0xAA);
        assert_eq!(entry(doc.as_ptr(), doc.len(), out.as_mut_ptr(), out.len() - 1), VB_TOO_SMALL);
        assert!(out.iter().all(|&b| b == 0xAA));
        assert_eq!(entry(std::ptr::null(), 0, out.as_mut_ptr(), out.len()), VB_NONE);

        // Damaged frames.
        let good = frame_entries(&[&doc, &doc]);
        let mut buf = vec![0u8; 4096];
        assert_eq!(versions(good.as_ptr(), good.len(), buf.as_mut_ptr(), buf.len()), 1);
        assert_eq!(buf[0], 0);
        for n in 0..good.len() {
            assert_eq!(versions(good.as_ptr(), n, buf.as_mut_ptr(), buf.len()), VB_NONE, "{n}");
        }
        let long = [good.as_slice(), &[0]].concat();
        assert_eq!(versions(long.as_ptr(), long.len(), buf.as_mut_ptr(), buf.len()), VB_NONE);
        let mut huge = good.clone();
        huge[..4].fill(0xFF);
        assert_eq!(versions(huge.as_ptr(), huge.len(), buf.as_mut_ptr(), buf.len()), VB_NONE);
        huge.copy_from_slice(&good);
        huge[4..8].fill(0xFF);
        assert_eq!(versions(huge.as_ptr(), huge.len(), buf.as_mut_ptr(), buf.len()), VB_NONE);

        let names = vb_merge::frame_domains(&[("localhost".into(), "localhost".into())]);
        let n = combine(good.as_ptr(), good.len(), names.as_ptr(), names.len(), buf.as_mut_ptr(), buf.len());
        assert!(n > 0);
        for k in 0..names.len() {
            let n = combine(good.as_ptr(), good.len(), names.as_ptr(), k, buf.as_mut_ptr(), buf.len());
            assert_eq!(n, VB_NONE, "{k}");
        }
    }
}

#[test]
fn return_codes() {
    check(vb_merge_entry, vb_merge_versions, vb_merge_combine);
    let Some(blood) = Blood::load_or_skip() else { return };
    let lib = blood.lib();
    assert_ne!(lib.addr("vb_merge_entry"), Some(vb_merge_entry as *const () as usize));
    lib.enter_thread();
    unsafe {
        check(
            lib.sym("vb_merge_entry").unwrap(),
            lib.sym("vb_merge_versions").unwrap(),
            lib.sym("vb_merge_combine").unwrap(),
        );
    }
    assert_eq!(lib.last_trap(), None);
}

/// The one place the two differ by contract: a name whose domain was not
/// passed in. The reference has its own list.
#[test]
fn a_name_without_its_domain() {
    let e = Entry { id: "a".into(), host: "www.bank.com".into(), ..Entry::default() };
    let list = frame_entries(&[write(&e)]);
    let none = vb_merge::frame_domains(&[]);
    assert!(RustRef.combine(&list, &none).is_some());
    let Some(blood) = Blood::load_or_skip() else { return };
    assert_eq!(blood.combine(&list, &none), None);
    assert_eq!(blood.take_trap(), None);
}

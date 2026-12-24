//! The C seam against the Rust reference: the same bytes, and the header's
//! return codes.

use vb_harness::seam_c::{
    vb_usage_add, vb_usage_entry, vb_usage_summary, CSeam, VB_NONE, VB_TOO_SMALL,
};
use vb_harness::usage::{RustRef, Usage};

const DAY: u64 = 86_400;
/// 4 October 2024: 40 days back is August, two months before.
const NOW: u64 = 20_000 * DAY + 5_000;

fn own() -> String {
    format!(
        r#"[["a",{}],["b",{}],["a",{}],["a",{}]]"#,
        NOW - 40 * DAY,
        NOW - 3 * DAY,
        NOW - 2 * DAY,
        NOW - 2 * DAY + 60 // within the hour: not counted
    )
}

fn records() -> String {
    let one = RustRef.add("", &own(), NOW).unwrap();
    let two = RustRef
        .add("", &format!(r#"[["a",{}],["c",{}]]"#, NOW - DAY, NOW - 200 * DAY), NOW)
        .unwrap();
    format!("[[1,{one}],[2,{two}]]")
}

#[test]
fn add_agrees() {
    let first = RustRef.add("", &own(), NOW).unwrap();
    assert_eq!(CSeam.add("", &own(), NOW).as_deref(), Some(first.as_str()));
    assert_eq!(
        first,
        format!(
            r#"{{"since":20000,"u":{{"a":[{},19960,1,19998,1],"b":[{},19997,1]}},"v":1}}"#,
            NOW - 2 * DAY,
            NOW - 3 * DAY
        )
    );
    // On top of a record, and the same list again counts nothing.
    let more = format!(r#"[["b",{}]]"#, NOW);
    let second = RustRef.add(&first, &more, NOW).unwrap();
    assert_eq!(CSeam.add(&first, &more, NOW).as_deref(), Some(second.as_str()));
    assert_eq!(RustRef.add(&second, &more, NOW), None);
    assert_eq!(CSeam.add(&second, &more, NOW), None);
}

#[test]
fn entry_and_summary_agree() {
    let recs = records();
    for id in ["a", "b", "c", "none"] {
        let want = RustRef.entry(&recs, id, NOW).unwrap();
        assert_eq!(CSeam.entry(&recs, id, NOW).as_deref(), Some(want.as_str()));
    }
    assert_eq!(
        RustRef.entry(&recs, "a", NOW).unwrap(),
        format!(
            r#"{{"devices":[[1,2],[2,1]],"last_used":{},"months":[0,0,0,0,0,0,0,0,0,1,0,2],"recent":3,"total":3}}"#,
            NOW - DAY
        )
    );
    let want = RustRef.summary(&recs, NOW).unwrap();
    assert_eq!(CSeam.summary(&recs, NOW).as_deref(), Some(want.as_str()));
    assert!(want.starts_with(r#"{"last_used":{"a":"#), "{want}");
    assert!(want.ends_with(&format!(r#""since":{}}}"#, 20_000 * DAY)), "{want}");
    // No record at all: nothing counted since anything.
    assert_eq!(
        CSeam.summary("[]", NOW).as_deref(),
        Some(r#"{"last_used":{},"recent":{},"since":null}"#)
    );
}

#[test]
fn invalid_input_is_none() {
    for (prev, own) in [("", "not json"), ("{", "[]"), ("", r#"[["a"]]"#), ("", r#"{"a":1}"#)] {
        assert_eq!(RustRef.add(prev, own, NOW), None, "{prev} {own}");
        assert_eq!(CSeam.add(prev, own, NOW), None, "{prev} {own}");
    }
    assert_eq!(CSeam.entry("nope", "a", NOW), None);
    assert_eq!(CSeam.summary(r#"[[300,{}]]"#, NOW), None); // a device id is a byte
    assert_eq!(CSeam.summary("", NOW), None);

    let mut out = [0u8; 256];
    let bad = [0xffu8, 0xfe];
    let own = own();
    unsafe {
        // Not UTF-8.
        assert_eq!(
            vb_usage_add(bad.as_ptr(), 2, own.as_ptr(), own.len(), NOW, out.as_mut_ptr(), 256),
            VB_NONE
        );
        assert_eq!(
            vb_usage_entry(b"[]".as_ptr(), 2, bad.as_ptr(), 2, NOW, out.as_mut_ptr(), 256),
            VB_NONE
        );
        assert_eq!(vb_usage_summary(bad.as_ptr(), 2, NOW, out.as_mut_ptr(), 256), VB_NONE);
        // Null with a length is no buffer.
        assert_eq!(vb_usage_summary(std::ptr::null(), 2, NOW, out.as_mut_ptr(), 256), VB_NONE);
    }
}

#[test]
fn return_codes() {
    let own = own();
    let want = RustRef.add("", &own, NOW).unwrap();
    let mut out = vec![0xAAu8; want.len()];
    unsafe {
        // Null and no length is an empty `prev`; an exact fit is enough.
        let n = vb_usage_add(
            std::ptr::null(),
            0,
            own.as_ptr(),
            own.len(),
            NOW,
            out.as_mut_ptr(),
            out.len(),
        );
        assert_eq!(n, want.len() as i32);
        assert_eq!(out, want.as_bytes());

        // One byte short, and no buffer at all.
        let n = vb_usage_add(
            std::ptr::null(),
            0,
            own.as_ptr(),
            own.len(),
            NOW,
            out.as_mut_ptr(),
            out.len() - 1,
        );
        assert_eq!(n, VB_TOO_SMALL);
        let n = vb_usage_summary(b"[]".as_ptr(), 2, NOW, std::ptr::null_mut(), 0);
        assert_eq!(n, VB_TOO_SMALL);

        // Nothing counted is VB_NONE whatever the buffer.
        let n = vb_usage_add(std::ptr::null(), 0, b"[]".as_ptr(), 2, NOW, std::ptr::null_mut(), 0);
        assert_eq!(n, VB_NONE);
    }
}

#[test]
fn a_result_past_the_first_buffer() {
    // A record well over 64 KiB: the wrapper grows its buffer.
    let own: Vec<String> = (0..6_000)
        .map(|i| format!(r#"["entry-number-{i:05}",{}]"#, NOW - (i % 700) * DAY))
        .collect();
    let own = format!("[{}]", own.join(","));
    let want = RustRef.add("", &own, NOW).unwrap();
    assert!(want.len() > 64 * 1024, "{}", want.len());
    assert_eq!(CSeam.add("", &own, NOW).as_deref(), Some(want.as_str()));
    let recs = format!("[[7,{want}]]");
    let want = RustRef.summary(&recs, NOW).unwrap();
    assert!(want.len() > 64 * 1024);
    assert_eq!(CSeam.summary(&recs, NOW).as_deref(), Some(want.as_str()));
}

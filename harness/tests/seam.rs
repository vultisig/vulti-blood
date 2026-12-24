//! The C seam against the Rust reference: the same bytes, and the header's
//! return codes.

use vb_harness::seam_c::{
    vb_usage_add, vb_usage_entry, vb_usage_summary, CSeam, VB_NONE, VB_TOO_SMALL,
};
use vb_harness::usage::{frame, RustRef, Usage};

const DAY: u64 = 86_400;
/// 4 October 2024: 40 days back is August, two months before.
const NOW: u64 = 20_000 * DAY + 5_000;

fn own() -> Vec<u8> {
    frame::own(&[
        ("a", NOW - 40 * DAY),
        ("b", NOW - 3 * DAY),
        ("a", NOW - 2 * DAY),
        ("a", NOW - 2 * DAY + 60), // within the hour: not counted
    ])
}

fn records() -> Vec<u8> {
    let one = RustRef.add(b"", &own(), NOW).unwrap();
    let two = RustRef
        .add(b"", &frame::own(&[("a", NOW - DAY), ("c", NOW - 200 * DAY)]), NOW)
        .unwrap();
    frame::records(&[(1u8, one), (2, two)])
}

#[test]
fn add_agrees() {
    let first = RustRef.add(b"", &own(), NOW).unwrap();
    assert_eq!(CSeam.add(b"", &own(), NOW).as_ref(), Some(&first));
    assert_eq!(
        String::from_utf8(first.clone()).unwrap(),
        format!(
            r#"{{"since":20000,"u":{{"a":[{},19960,1,19998,1],"b":[{},19997,1]}},"v":1}}"#,
            NOW - 2 * DAY,
            NOW - 3 * DAY
        )
    );
    // On top of a record, and the same list again counts nothing.
    let more = frame::own(&[("b", NOW)]);
    let second = RustRef.add(&first, &more, NOW).unwrap();
    assert_eq!(CSeam.add(&first, &more, NOW).as_ref(), Some(&second));
    assert_eq!(RustRef.add(&second, &more, NOW), None);
    assert_eq!(CSeam.add(&second, &more, NOW), None);
}

#[test]
fn entry_and_summary_agree() {
    let recs = records();
    for id in ["a", "b", "c", "none"] {
        let want = RustRef.entry(&recs, id.as_bytes(), NOW).unwrap();
        assert_eq!(CSeam.entry(&recs, id.as_bytes(), NOW).as_ref(), Some(&want));
    }
    assert_eq!(
        frame::EntryOut::read(&RustRef.entry(&recs, b"a", NOW).unwrap()).unwrap(),
        frame::EntryOut {
            total: 3,
            recent: 3,
            last_used: NOW - DAY,
            months: vec![0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 2],
            devices: vec![(1, 2), (2, 1)],
        }
    );
    let want = RustRef.summary(&recs, NOW).unwrap();
    assert_eq!(CSeam.summary(&recs, NOW).as_ref(), Some(&want));
    assert_eq!(
        frame::SummaryOut::read(&want).unwrap(),
        frame::SummaryOut {
            since: Some(20_000 * DAY),
            entries: vec![
                (b"a".to_vec(), 3, NOW - DAY),
                (b"b".to_vec(), 1, NOW - 3 * DAY),
                (b"c".to_vec(), 0, NOW - 200 * DAY),
            ],
        }
    );
    // No record at all: nothing counted since anything.
    let none = frame::records::<&str>(&[]);
    assert_eq!(
        CSeam.summary(&none, NOW).and_then(|b| frame::SummaryOut::read(&b)),
        Some(frame::SummaryOut { since: None, entries: vec![] })
    );
}

#[test]
fn invalid_input_is_none() {
    let no_own = frame::own::<&str>(&[]);
    let cases: [(&[u8], &[u8]); 5] = [
        (b"", b"not a frame"),
        (b"{", &no_own),
        (b"", &[1, 0, 0, 0]),             // one use promised, none there
        (b"", &[0, 0, 0, 0, 9]),          // a byte left over
        (b"\xff\xfe", &own()),            // notes that are not UTF-8
    ];
    for (prev, own) in cases {
        assert_eq!(RustRef.add(prev, own, NOW), None, "{prev:?} {own:?}");
        assert_eq!(CSeam.add(prev, own, NOW), None, "{prev:?} {own:?}");
    }
    assert_eq!(CSeam.entry(b"nop", b"a", NOW), None);
    assert_eq!(CSeam.entry(&records(), b"\xff", NOW), None); // an id is text
    assert_eq!(CSeam.summary(b"", NOW), None);
    // Notes that are not a record are skipped, not refused.
    let skipped = frame::records(&[(1u8, &b"\xff"[..]), (2, b"{}")]);
    assert_eq!(
        CSeam.summary(&skipped, NOW).and_then(|b| frame::SummaryOut::read(&b)),
        Some(frame::SummaryOut { since: None, entries: vec![] })
    );

    let mut out = [0u8; 256];
    unsafe {
        // Null with a length is no buffer.
        assert_eq!(vb_usage_summary(std::ptr::null(), 2, NOW, out.as_mut_ptr(), 256), VB_NONE);
        assert_eq!(
            vb_usage_entry(std::ptr::null(), 4, b"a".as_ptr(), 1, NOW, out.as_mut_ptr(), 256),
            VB_NONE
        );
    }
}

#[test]
fn return_codes() {
    let own = own();
    let want = RustRef.add(b"", &own, NOW).unwrap();
    let mut out = vec![0xAAu8; want.len()];
    let none = frame::records::<&str>(&[]);
    let no_own = frame::own::<&str>(&[]);
    unsafe {
        // Null and no length is an empty `prev`; an exact fit is enough.
        let n = vb_usage_add(std::ptr::null(), 0, own.as_ptr(), own.len(), NOW, out.as_mut_ptr(), out.len());
        assert_eq!(n, want.len() as i32);
        assert_eq!(out, want);

        // One byte short, and no buffer at all.
        let n = vb_usage_add(std::ptr::null(), 0, own.as_ptr(), own.len(), NOW, out.as_mut_ptr(), out.len() - 1);
        assert_eq!(n, VB_TOO_SMALL);
        let n = vb_usage_summary(none.as_ptr(), none.len(), NOW, std::ptr::null_mut(), 0);
        assert_eq!(n, VB_TOO_SMALL);

        // Nothing counted is VB_NONE whatever the buffer.
        let n = vb_usage_add(std::ptr::null(), 0, no_own.as_ptr(), no_own.len(), NOW, std::ptr::null_mut(), 0);
        assert_eq!(n, VB_NONE);
    }
}

#[test]
fn a_result_past_the_first_buffer() {
    // A record well over 64 KiB: the wrapper grows its buffer.
    let uses: Vec<(String, u64)> = (0..6_000u64)
        .map(|i| (format!("entry-number-{i:05}"), NOW - (i % 700) * DAY))
        .collect();
    let own = frame::own(&uses);
    let want = RustRef.add(b"", &own, NOW).unwrap();
    assert!(want.len() > 64 * 1024, "{}", want.len());
    assert_eq!(CSeam.add(b"", &own, NOW).as_ref(), Some(&want));
    let recs = frame::records(&[(7u8, want)]);
    let want = RustRef.summary(&recs, NOW).unwrap();
    assert!(want.len() > 64 * 1024);
    assert_eq!(CSeam.summary(&recs, NOW).as_ref(), Some(&want));
}

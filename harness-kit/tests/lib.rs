//! [`vb_kit::Lib`] against a real Blood library: `usage`, the first port,
//! when it is built (`scripts/build-blood.sh usage`).

use vb_kit::*;

type SummaryFn = unsafe extern "C" fn(*const u8, usize, u64, *mut u8, usize) -> i32;

#[test]
fn loads_calls_and_sees_traps() {
    let Some(lib) = Lib::load_or_skip("usage") else {
        return;
    };
    assert_eq!(lib.module(), "usage");
    assert!(lib.reports_traps(), "a Blood cdylib exports blood_last_trap_code");
    assert!(unsafe { lib.sym::<SummaryFn>("vb_no_such_symbol") }.is_err());
    let summary: SummaryFn = unsafe { lib.sym("vb_usage_summary") }.unwrap();
    assert!(lib.addr("vb_usage_summary").is_some());

    let recs = [0u8; 4]; // no records
    // A good call: one device's record with one entry (seam/usage.h).
    let now = 1_800_000_000u64;
    let day = now / 86_400;
    let notes = format!(r#"{{"v":1,"since":{day},"u":{{"e1":[{now},{day},3]}}}}"#);
    let mut one = Frame::new();
    one.count(1).u8(7).str(&notes);
    let mut want = Frame::new();
    want.u8(1).u64(day * 86_400).count(1).str("e1").u32(3).u64(now);
    let out = lib.call(|out, cap| unsafe { summary(one.0.as_ptr(), one.0.len(), now, out, cap) });
    assert_eq!(out.bytes(), Some(want.as_slice()));
    assert_eq!(lib.take_trap(), None);
    assert_eq!(lib.traps(), 0);

    // No result is not a trap.
    let bad = b"nonsense";
    let out = lib.call(|out, cap| unsafe { summary(bad.as_ptr(), bad.len(), 0, out, cap) });
    assert_eq!(out, Out::None);
    assert_eq!(lib.take_trap(), None);

    // A trapping call: the output buffer overlapping the input, which
    // Blood's entry wrapper refuses.
    let mut both = vec![0u8; 4096];
    // (No records: a count of 0.)
    let p = both.as_mut_ptr();
    let out = lib.call(|_, _| unsafe { summary(p, 4, 0, p, 4096) });
    assert_eq!(out, Out::Trapped0);
    let trap = lib.take_trap().expect("the overlap traps");
    println!("the overlap: {trap}");
    assert_ne!(trap.code, 0);
    assert_eq!(lib.take_trap(), None, "taken once");
    assert_eq!(lib.traps(), 1);

    // The raw path: the same call through the pointer, then the record.
    lib.enter_thread();
    let n = unsafe { summary(p, 4, 0, p, 4096) };
    assert_eq!(n, 0, "a trapped export returns zero");
    let raw = lib.last_trap().expect("the record of the raw call");
    assert_eq!(raw.code, trap.code);
    assert_eq!(lib.last_trap(), Some(raw), "reading does not clear it");
    assert_eq!(lib.traps(), 1, "only `call` counts");

    // A null pointer with a length is refused the same way.
    let mut buf = vec![0u8; 256];
    let n = unsafe { summary(std::ptr::null(), 5, 0, buf.as_mut_ptr(), buf.len()) };
    assert_eq!(n, 0);
    assert!(lib.last_trap().is_some());

    // The record is per call: a good call after a trap clears it.
    let n = unsafe { summary(recs.as_ptr(), recs.len(), 0, buf.as_mut_ptr(), buf.len()) };
    assert!(n > 0);
    assert_eq!(lib.last_trap(), None);
    // As does a call with no result.
    let _ = unsafe { summary(p, 4, 0, p, 4096) };
    let n = unsafe { summary(bad.as_ptr(), bad.len(), 0, buf.as_mut_ptr(), buf.len()) };
    assert_eq!(n, VB_NONE);
    assert_eq!(lib.last_trap(), None);

    // And through `call`, a good call after a trap is not blamed.
    let _ = lib.call(|_, _| unsafe { summary(p, 4, 0, p, 4096) });
    let _ = lib.take_trap();
    let out = lib.call(|out, cap| unsafe { summary(recs.as_ptr(), recs.len(), 0, out, cap) });
    assert!(out.bytes().is_some());
    assert_eq!(lib.take_trap(), None);
    assert_eq!(lib.traps(), 2);

    // Another thread loads the library again (the same handle) and
    // enters the runtime on its own; `Lib` itself stays on one thread.
    std::thread::spawn(|| {
        let lib = Lib::load("usage").unwrap();
        let summary: SummaryFn = unsafe { lib.sym("vb_usage_summary") }.unwrap();
        let recs = [0u8; 4];
        let out = lib.call(|out, cap| unsafe { summary(recs.as_ptr(), recs.len(), 0, out, cap) });
        assert!(out.bytes().is_some());
        assert_eq!(lib.take_trap(), None);
    })
    .join()
    .unwrap();
}

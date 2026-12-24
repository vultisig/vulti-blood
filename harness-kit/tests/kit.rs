//! The kit's own pieces, without a Blood library.

use vb_kit::*;

#[test]
fn framing_round_trips() {
    let mut f = Frame::new();
    f.u8(7).u32(0xDEAD_BEEF).u64(u64::MAX - 1).f32(-0.0).f64(1.5);
    f.bytes(b"").str("héllo").count(2).u8(1).u8(2).raw(&[9, 9]);
    let v = f.into_vec();
    assert_eq!(&v[..5], &[7, 0xEF, 0xBE, 0xAD, 0xDE]);
    let mut r = Reader::new(&v);
    assert_eq!(r.u8(), Some(7));
    assert_eq!(r.u32(), Some(0xDEAD_BEEF));
    assert_eq!(r.u64(), Some(u64::MAX - 1));
    assert_eq!(r.f32().map(f32::to_bits), Some((-0.0f32).to_bits()));
    assert_eq!(r.f64(), Some(1.5));
    assert_eq!(r.bytes(), Some(&b""[..]));
    assert_eq!(r.str(), Some("héllo"));
    assert_eq!(r.count(), Some(2));
    assert_eq!((r.u8(), r.u8()), (Some(1), Some(2)));
    assert!(!r.finished());
    assert_eq!(r.raw(2), Some(&[9u8, 9][..]));
    assert!(r.finished());
    assert_eq!(r.u8(), None);
}

#[test]
fn a_short_read_leaves_the_position() {
    // A length of 5 with 2 bytes behind it.
    let v = [5u8, 0, 0, 0, 1, 2];
    let mut r = Reader::new(&v);
    assert_eq!(r.bytes(), None);
    assert_eq!(r.pos(), 0);
    assert_eq!(r.u64(), None);
    assert_eq!(r.pos(), 0);
    assert_eq!(r.u32(), Some(5));
    // Not UTF-8.
    let v = [2u8, 0, 0, 0, 0xFF, 0xFE];
    let mut r = Reader::new(&v);
    assert_eq!(r.str(), None);
    assert_eq!(r.pos(), 0);
    assert_eq!(r.bytes(), Some(&[0xFFu8, 0xFE][..]));
}

#[test]
fn rng_is_splitmix64() {
    // The published first outputs for seed 0.
    let mut r = Rng::new(0);
    assert_eq!(r.next_u64(), 0xE220_A839_7B1D_CDAF);
    assert_eq!(r.next_u64(), 0x6E78_9E6A_A1B9_65F4);
    assert_eq!(r.next_u64(), 0x06C4_5D18_8009_454F);
    // The same seed, the same everything.
    let (mut a, mut b) = (Rng::new(42), Rng::new(42));
    assert_eq!(a.text(200), b.text(200));
    assert_eq!(a.bytes(33), b.bytes(33));
    assert_eq!(a.ascii(50), b.ascii(50));
    assert_eq!(a.next_u64(), b.next_u64());
}

#[test]
fn rng_helpers_stay_in_range() {
    let mut r = Rng::new(7);
    assert_eq!(r.below(0), 0);
    assert_eq!(r.range(5, 5), 5);
    for _ in 0..2_000 {
        assert!(r.below(10) < 10);
        let x = r.range(3, 9);
        assert!((3..9).contains(&x));
        let f = r.f32_unit();
        assert!((0.0..1.0).contains(&f));
        assert!(!r.chance(0, 5));
        assert!(r.chance(5, 5));
    }
    assert_eq!(r.bytes(13).len(), 13);
    assert_eq!(r.ascii(40).len(), 40);
    assert!(r.ascii(40).bytes().all(|b| (0x20..0x7F).contains(&b)));
    let t = r.text(500);
    assert_eq!(t.chars().count(), 500);
    assert!(t.len() > 500, "some characters take several bytes");
    assert!([1, 2, 3].contains(r.pick(&[1, 2, 3])));
    let mut v = Vec::new();
    r.damage(&mut v);
    assert_eq!(v.len(), 1);
    let orig = r.bytes(64);
    let mut changed = 0;
    for _ in 0..200 {
        let mut v = orig.clone();
        r.damage(&mut v);
        changed += (v != orig) as usize;
    }
    assert_eq!(changed, 200);
}

#[test]
fn tally_counts_and_shows() {
    let mut t = Tally::new();
    t.case("add", 0, Some(b"abc"), Some(b"abc"), None);
    t.case("add", 1, None, None, None);
    assert_eq!((t.cases(), t.mismatches()), (2, 0));
    t.assert_clean();
    t.case("add", 2, Some(b"abcdef"), Some(b"abcxef"), None);
    t.case("add", 3, Some(b"abc"), None, None);
    t.case("add", 4, Some(b"abc"), Some(b"abcd"), None);
    t.case("add", 5, Some(b"x"), Some(b"y"), None);
    let trap = Trap { code: 9, msg: "assertion_failed".into() };
    // A trap is a mismatch even when the bytes agree.
    t.case("sum", 6, None, None, Some(&trap));
    t.case("sum", 7, Some(&[0xFF, 0x00]), Some(&[0xFF, 0x01]), None);
    assert_eq!((t.cases(), t.mismatches()), (8, 6));
    assert_eq!(t.ops["add"], (6, 4, 0));
    assert_eq!(t.ops["sum"], (2, 2, 1));
    let r = t.report();
    assert!(r.contains("add: 6 cases, 4 mismatches"), "{r}");
    assert!(r.contains("sum: 2 cases, 2 mismatches (1 of them traps)"), "{r}");
    assert!(r.contains("case 2 (add): differs at byte 3"), "{r}");
    assert!(r.contains("case 4 (add): differs at byte 3"), "{r}");
    assert!(r.contains("<no result>"), "{r}");
    // Only the first three of an op are kept.
    assert!(!r.contains("case 5 (add)"), "{r}");
    assert!(r.contains("trapped: trap 9 (assertion_failed)"), "{r}");
    // Lengths and hashes, not the bytes, unless asked for.
    assert!(r.contains("2 bytes in all, hash "), "{r}");
    if std::env::var("VB_SHOW_BYTES").as_deref() != Ok("1") {
        assert!(!r.contains("abc") && !r.contains("ff01"), "{r}");
    } else {
        // Not UTF-8: hex.
        assert!(r.contains("ff01 (2 bytes in all"), "{r}");
    }
    assert!(std::panic::catch_unwind(|| t.assert_clean()).is_err());
}

#[test]
fn call_out_grows_once_and_keeps_its_size() {
    let big = vec![0xABu8; 300_000];
    let mut calls = 0;
    let fill = |calls: &mut i32, out: *mut u8, cap: usize| {
        *calls += 1;
        unsafe { write_out(Some(&big), out, cap) }
    };
    let got = call_out(|out, cap| fill(&mut calls, out, cap));
    assert_eq!(got.bytes(), Some(&big[..]));
    assert!(calls > 1, "64 KiB first, then doubled");
    // The buffer stays grown on this thread.
    calls = 0;
    assert_eq!(call_out(|out, cap| fill(&mut calls, out, cap)).into_bytes(), Some(big.clone()));
    assert_eq!(calls, 1);
    assert_eq!(call_out(|_, _| VB_NONE), Out::None);
    assert_eq!(call_out(|_, _| 0), Out::Trapped0);
    assert!(call_out(|_, _| 0).is_trap());
}

#[test]
fn write_out_and_slice() {
    let mut buf = [0u8; 4];
    unsafe {
        assert_eq!(write_out(None, buf.as_mut_ptr(), 4), VB_NONE);
        assert_eq!(write_out(Some(b"abcde"), buf.as_mut_ptr(), 4), VB_TOO_SMALL);
        assert_eq!(buf, [0; 4], "nothing written");
        // An exact fit.
        assert_eq!(write_out(Some(b"abcd"), buf.as_mut_ptr(), 4), 4);
        assert_eq!(&buf, b"abcd");
        assert_eq!(write_out(Some(b"x"), std::ptr::null_mut(), 0), VB_TOO_SMALL);
        assert_eq!(slice(std::ptr::null(), 0), Some(&[][..]));
        assert_eq!(slice(std::ptr::null(), 3), None);
        assert_eq!(slice(buf.as_ptr(), 2), Some(&b"ab"[..]));
    }
}

#[test]
fn float_diff_measures() {
    let a = [1.0f32, 2.0, 0.0, f32::NAN];
    assert!(float_diff(&a, &a).same());
    let next = f32::from_bits(2.0f32.to_bits() + 3);
    let d = float_diff(&a, &[1.0, next, -0.0, f32::NAN]);
    assert_eq!(d.differing, 2);
    assert_eq!(d.max_ulp, 3);
    assert_eq!(d.first_index, Some(1));
    assert!(d.max_abs > 0.0 && d.max_abs < 1e-5);
    // Across zero: the smallest positive and negative numbers are 2 apart.
    let tiny = f32::from_bits(1);
    assert_eq!(float_diff(&[tiny], &[-tiny]).max_ulp, 2);
    let d = float_diff(&[1.0], &[f32::NAN]);
    assert_eq!((d.differing, d.max_ulp), (1, u32::MAX));
    let d = float_diff(&[1.0, 2.0], &[1.0]);
    assert_eq!((d.differing, d.first_index, d.max_ulp), (1, Some(1), u32::MAX));
    assert_eq!(f32s_of(&1.5f32.to_le_bytes()), Some(vec![1.5]));
    assert_eq!(f32s_of(&[0, 0, 0]), None);
}

#[test]
fn time_and_paths() {
    let mut n = 0;
    let t = time(2, 5, || n += 1);
    assert_eq!(n, 7);
    assert!(t.fastest_ns <= t.median_ns);
    assert_eq!(fmt_ms(2_154_000), "2.154 ms");
    assert!(repo_root().join("PORTING.md").is_file());
    assert!(Lib::path("nosuch").ends_with("target/blood/libvb_nosuch.dylib")
        || Lib::path("nosuch").ends_with("target/blood/libvb_nosuch.so"));
    assert!(Lib::load("nosuch").is_err());
    assert!(!Lib::built("nosuch"));
}

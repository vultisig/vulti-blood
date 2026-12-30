//! The module reads its entries from text: a list with a byte that is no
//! UTF-8 anywhere is refused, whole, by both sides (harness/sjson has the
//! reader's own tests).

use vb_health::{CSeam, Health, RustRef};
use vb_kit::{Frame, Rng};

#[test]
fn entries_that_are_not_utf8() {
    let Some(blood) = CSeam::blood() else { return };
    let login = r#"{"id":"a","host":"bank.com","username":"u","password":"p","notes":"n","quick":true,"updated_at":9,"alt_hosts":["b.org"]}"#;
    let mut r = Rng::new(5);
    let (mut read, mut refused) = (0, 0);
    for i in 0..20_000 {
        let mut doc = login.as_bytes().to_vec();
        if r.chance(3, 4) {
            vb_kit::ill_formed(&mut r, &mut doc);
        }
        let mut f = Frame::new();
        f.count(2).bytes(login.as_bytes()).bytes(&doc);
        let list = f.into_vec();
        let want = RustRef.breach_prefixes(&list);
        if want.is_some() { read += 1 } else { refused += 1 }
        assert!(blood.breach_prefixes(&list) == want, "case {i}: Rust {}", want.is_some());
        assert!(blood.take_trap().is_none(), "case {i}");
    }
    println!("ill-formed entries, health: {read} read, {refused} refused, 0 differ");
    assert!(read > 3000 && refused > 3000);
}

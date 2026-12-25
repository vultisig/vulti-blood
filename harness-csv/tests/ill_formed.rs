//! The modules read their entries from text: a list with a byte that is no
//! UTF-8 anywhere is refused, whole, by both sides (harness-sjson has the
//! reader's own tests).

use vb_csv::blood::Blood;
use vb_csv::{frame, reference, Csv};
use vb_kit::Rng;

#[test]
fn entries_that_are_not_utf8() {
    let Some(blood) = Blood::load() else { return };
    blood.lib.enter_thread();
    let login = r#"{"id":"a","host":"bank.com","username":"u","password":"p","notes":"n","quick":true,"updated_at":9,"alt_hosts":["b.org"]}"#;
    let mut r = Rng::new(5);
    let (mut read, mut refused) = (0, 0);
    for i in 0..20_000 {
        let mut doc = login.as_bytes().to_vec();
        if r.chance(3, 4) {
            vb_kit::ill_formed(&mut r, &mut doc);
        }
        let list = frame(&[login.as_bytes(), &doc]);
        for op in 0..2 {
            let want = reference(op, &list);
            if want.is_some() { read += 1 } else { refused += 1 }
            let (got, trap) = blood.call(op, &list);
            assert!(trap.is_none(), "case {i}");
            assert!(got == want, "case {i}, operation {op}: Rust {}, Blood {}", want.is_some(), got.is_some());
        }
    }
    println!("ill-formed entries, csv: {read} read, {refused} refused, 0 differ");
    assert!(read > 5000 && refused > 5000);
}

//! vectors/item.jsonl against the reference (directly and through its own
//! C exports) and against the Blood library.

use vb_item::{blood::BloodSeam, gen, reference::RustRef, seam_c, tally::Tally, vectors, ItemOps, OPS};
use vb_kit::VB_TOO_SMALL;

#[test]
fn the_reference_reproduces_the_vectors() {
    let file = vectors::read();
    assert!(file.len() >= 600);
    for op in OPS {
        assert!(file.iter().any(|(o, ..)| o == op), "no case of {op}");
    }
    let cases = gen::cases();
    assert_eq!(cases.len(), file.len(), "the file is not this generator's");
    let (mut direct, mut c) = (Tally::new(), Tally::new());
    for (i, ((op, args, want), case)) in file.iter().zip(&cases).enumerate() {
        assert!(op == case.op && *args == case.args, "line {} is not this generator's", i + 1);
        let a: Vec<&[u8]> = args.iter().map(Vec::as_slice).collect();
        direct.case(op, i + 1, want.as_deref(), RustRef.run(op, &a).as_deref(), None);
        c.case(op, i + 1, want.as_deref(), seam_c::CSeam.run(op, &a).as_deref(), None);
    }
    direct.assert_clean();
    c.assert_clean();
}

#[test]
fn blood_reproduces_the_vectors() {
    let Some(blood) = BloodSeam::load_or_skip() else { return };
    // Its own symbols, not this crate's.
    assert_ne!(blood.lib.addr("vb_item_json"), Some(seam_c::vb_item_json as *const () as usize));
    let mut tally = Tally::new();
    for (i, (op, args, want)) in vectors::read().iter().enumerate() {
        let a: Vec<&[u8]> = args.iter().map(Vec::as_slice).collect();
        let got = blood.run(op, &a);
        tally.case(op, i + 1, want.as_deref(), got.as_deref(), blood.lib.take_trap().as_ref());
    }
    println!("Blood against vectors/item.jsonl, {} cases:\n{}", tally.cases(), tally.report());
    tally.assert_clean();
}

/// An exact fit succeeds; a byte less is refused and writes nothing.
#[test]
fn both_keep_the_buffer_rules() {
    let blood = BloodSeam::load_or_skip();
    for c in gen::edge_cases() {
        let a: Vec<&[u8]> = c.args.iter().map(Vec::as_slice).collect();
        let Some(want) = RustRef.run(c.op, &a) else { continue };
        let mut sides = vec![seam_c::own(c.op)];
        if let Some(b) = &blood {
            b.lib.enter_thread();
            sides.push(b.raw(c.op));
        }
        for f in sides {
            let mut buf = vec![0xAAu8; want.len()];
            assert_eq!(unsafe { f.call(&a, buf.as_mut_ptr(), want.len() - 1) }, VB_TOO_SMALL);
            assert!(buf.iter().all(|&x| x == 0xAA), "{}: wrote on VB_TOO_SMALL", c.op);
            assert_eq!(unsafe { f.call(&a, buf.as_mut_ptr(), want.len()) }, want.len() as i32);
            assert!(buf == want, "{}: not the reference's bytes", c.op);
        }
    }
    assert!(blood.is_none_or(|b| b.lib.take_trap().is_none()));
}

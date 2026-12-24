//! A megabyte of text made to be slow or to lead outside a line, to the
//! reference and to the Blood library: the same answer, no panic and no
//! trap, and four times the text takes about four times as long.

use std::time::{Duration, Instant};
use vb_idscan::{gen, BloodSeam, CSeam, Idscan};

/// `n` bytes or a little more, of `piece` over and over.
fn text(piece: &str, n: usize) -> String {
    piece.repeat(n / piece.len() + 1)
}

fn lines(pieces: &[&str], n: usize) -> Vec<String> {
    let one: usize = pieces.iter().map(|p| p.len()).sum();
    (0..n / one).flat_map(|_| pieces.iter().map(|p| p.to_string())).collect()
}

fn cases(n: usize) -> Vec<(&'static str, gen::Case)> {
    let mut v = Vec::new();
    let code = |s: String| gen::aamva(&format!("ANSI 636014{s}"));
    v.push(("aamva, markers", code(text("DLDL", n))));
    v.push(("aamva, elements", code(text("DAQ1\n", n))));
    v.push(("aamva, as long as one can be", code(text("DLDAQ", 8_100))));
    v.push(("aamva, letters of two bytes", code(text("DLÑ", 8_100))));
    v.push(("mrz, zones with a misread number", gen::mrz(&lines(&[gen::TD3[0], "L8989O2C36UTO7408122F1204159ZE184226B<<<<<10", "L898902C4", "1898902C4"], n))));
    v.push(("mrz, zones short of fillers", gen::mrz(&lines(&[gen::TD3[0], "L898902C36UTO7408122F1204159Z<E<1<8<4<2<1"], n))));
    v.push(("mrz, numbers", gen::mrz(&[vec![text("L898902C3 1898902C3 ", n)], lines(&gen::TD3, 200)].concat())));
    v.push(("mrz, one line", gen::mrz(&[text("P<A<", n), text("<", n)])));
    for (name, piece) in [
        ("printed, dates", "01/02/2030 "), ("printed, not dates", "1 02 "), ("printed, labels", "LICENCE NO "),
        ("printed, misread labels", "LICENCEN"), ("printed, starts of labels", "L I C "), ("printed, words", "A "),
        ("printed, letters of two bytes", "Ñ"),
    ] {
        v.push((name, gen::printed::<_, &str>(&["LICENCE".into(), text(piece, n)], &[])));
        let mut many = lines(&[piece], n);
        many.push("LICENCE".into());
        v.push((name, gen::printed::<_, &str>(&many, &[])));
    }
    v
}

#[test]
fn a_megabyte_is_read_in_line_with_its_length() {
    let Some(blood) = BloodSeam::load_or_skip() else {
        return;
    };
    let time = |u: &dyn Idscan, c: &gen::Case| {
        let run = || {
            let from = Instant::now();
            let out = u.run(c);
            (from.elapsed(), out)
        };
        let (a, out) = run();
        (a.min(run().0), out)
    };
    println!("ms: Rust 256 KB, 1 MB; Blood 256 KB, 1 MB");
    for ((name, small), (_, large)) in cases(1 << 18).iter().zip(&cases(1 << 20)) {
        let mut row = Vec::new();
        for c in [small, large] {
            let (rust, want) = time(&CSeam, c);
            let (took, got) = time(&blood, c);
            assert!(!want.is_trap(), "{name}: the reference panicked");
            assert!(blood.lib.take_trap().is_none(), "{name}: a trap");
            assert!(want == got, "{name}: not the same answer");
            row.push((rust, took));
        }
        let ms = |d: Duration| d.as_secs_f64() * 1e3;
        println!("  {name}: {:.1}, {:.1}; {:.1}, {:.1}", ms(row[0].0), ms(row[1].0), ms(row[0].1), ms(row[1].1));
        // Sixteen times would be a square; a busy machine is allowed for.
        for (a, b) in [(row[0].0, row[1].0), (row[0].1, row[1].1)] {
            assert!(b < Duration::from_millis(200) || b < a * 12, "{name}: {a:?}, then {b:?}");
        }
    }
}

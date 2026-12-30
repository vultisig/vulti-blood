//! What the hardening changed, against the port's first pin: the same
//! random bytes still make the same password, and every strength line
//! that was right is the same text. `vulti-core-before` is the reference
//! at 336499a3.

use vb_genpass::{gen, Case, Genpass, RustRef, Supplied};
use vulti_core_before::genpass::{self as before, PasswordStyle};

/// The old answer, `None` where it gave none.
fn old(c: &Case) -> Option<Vec<u8>> {
    let style = |s: &vb_genpass::Style| {
        s.get().map(|s| PasswordStyle { words: s.words, digits: s.digits, special: s.special })
    };
    Some(match c {
        Case::Generate { style: s, random } => {
            let mut rng = Supplied::new(random);
            let p = before::generate_password(style(s)?, &mut rng).ok()?;
            if rng.ran_out {
                return None;
            }
            [&(rng.used as u32).to_le_bytes()[..], p.as_bytes()].concat()
        }
        Case::Bits(s) => before::password_bits(style(s)?).to_le_bytes().to_vec(),
        Case::CrackTimes(s) => {
            let t = before::crack_times(style(s)?);
            [t.careless_secs.to_bits().to_le_bytes(), t.proper_secs.to_bits().to_le_bytes()].concat()
        }
        Case::Duration(b) => before::human_duration(f64::from_bits(*b)).into_bytes(),
        Case::Strength(s) => before::strength_line(style(s)?).into_bytes(),
    })
}

/// The wrong texts, and what each is now.
const FIXED: [(&str, &str); 6] = [
    ("60 seconds", "1 minute"),
    ("60 minutes", "1 hour"),
    ("24 hours", "1 day"),
    ("12 months", "1 year"),
    ("1000 billion years", "990 billion years"),
    ("0 years", "under a second"),
];

#[test]
fn only_what_was_wrong_changed() {
    let (mut same, mut fixed, mut longer) = (0, 0, 0);
    for c in gen::cases().iter().chain(&gen::random_cases(2, 200_000)) {
        let (was, is) = (old(c), RustRef.run(c));
        if was == is {
            same += 1;
            continue;
        }
        let is = String::from_utf8(is.expect("no answer was lost")).unwrap();
        match c {
            // Six to ten words had no password at all.
            Case::Generate { style, .. } => {
                assert!(was.is_none() && (6..=10).contains(&style.words), "{c:?}");
                longer += 1;
            }
            Case::Duration(_) => {
                let was = String::from_utf8(was.unwrap()).unwrap();
                assert!(FIXED.contains(&(was.as_str(), is.as_str())), "{was:?} became {is:?}");
                fixed += 1;
            }
            _ => panic!("{} changed for {c:?}", c.op()),
        }
    }
    println!("{same} answers the same, {fixed} durations fixed, {longer} passwords of 6 to 10 words that were refused");
    assert!(fixed > 50 && longer > 1000);
}

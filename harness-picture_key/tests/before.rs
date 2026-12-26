//! vectors/picture_key.before.txt has the answers from before the hardening
//! (blood/picture_key/HARDENING.md). Each still stands but those named
//! here: 34 lists of the ways round a tile may lie, which are shorter, and
//! 5 calls the seam refused: 4 because the Rust panicked on them, and one
//! of `hide` with too few bytes, which is now asked and says "nothing".
//!
//! The gallery's pictures and the damages are drawn otherwise at 3f6bfc16 than
//! at 1b34077a, so once the vectors are written again (on a Mac: they are of
//! its libm) the cases made of them are other cases: those are counted, not
//! compared.

use std::collections::HashMap;

/// A line's input (name, operation, numbers, hash of the slices), its answer.
fn lines(file: &str) -> Vec<(String, String)> {
    let path = vb_kit::repo_root().join("vectors").join(file);
    let text = std::fs::read_to_string(path).expect(file);
    let cut = |l: &str| {
        let at = l.match_indices(' ').nth(3).expect("five fields").0;
        (l[..at].to_string(), l[at + 1..].to_string())
    };
    text.lines().filter(|l| !l.starts_with('#')).map(cut).collect()
}

#[test]
fn the_answers_from_before_stand() {
    let old = lines("picture_key.before.txt");
    let now: HashMap<_, _> = lines("picture_key.txt").into_iter().collect();
    let (mut same, mut ways, mut gone, mut answered) = (0, 0, 0, Vec::new());
    for (input, was) in &old {
        let Some(is) = now.get(input) else {
            gone += 1;
            continue;
        };
        let mut words = input.split(' ');
        let (name, op) = (words.next().unwrap(), words.next().unwrap());
        let size = |a: &str| a.split(' ').next().unwrap().to_string();
        if is == was {
            same += 1;
        } else if op == "orient" {
            // All 16 ways of 28 bytes; now only the best 3, which are all
            // that was ever tried.
            assert_eq!((size(was), size(is)), ("456".into(), "92".into()), "{name}");
            ways += 1;
        } else {
            assert_eq!(was, "none", "{name}");
            answered.push((name.to_string(), size(is)));
        }
    }
    let want = [
        ("refused/thin", "4"),
        ("refused/fold-horizon", "4096"),
        ("refused/range", "32"),
        ("refused/hide", "4"),
        ("refused/hide-thin", "4"),
    ];
    let got: Vec<_> = answered.iter().map(|(n, s)| (n.as_str(), s.as_str())).collect();
    if gone == 0 {
        assert_eq!(got, want);
        assert_eq!((same, ways), (986, 34));
    }
    assert_eq!((same + ways + gone + answered.len(), old.len()), (1025, 1025));
    assert!(same > 700, "{same} are the same, {gone} gone");
    println!("{gone} are other cases now; {same} answers of {} stand, {ways} lists are shorter, 5 refusals are answered", old.len());
}

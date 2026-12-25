//! No password the Blood library makes is left in memory once the caller has
//! wiped its own buffers: tests/wipe.c. macOS and Linux.
#![cfg(any(target_os = "macos", target_os = "linux"))]

use std::{path::Path, process::Command};

#[test]
fn blood_leaves_no_password_in_memory() {
    let root = Path::new(env!("CARGO_MANIFEST_DIR"));
    let out = Path::new(env!("CARGO_TARGET_TMPDIR"));
    let Some((program, lib)) = vb_kit::wipe_program("genpass", &root.join("tests/wipe.c"), &[], out) else {
        return;
    };
    let mut left = Vec::new();
    for case in ["control", "supplied", "small", "system"] {
        for words in ["3", "10"] {
            let ran = Command::new(&program).arg(&lib).args([case, words]).output().unwrap();
            assert!(ran.status.success(), "{case}: {:?}", ran.status);
            let line = String::from_utf8(ran.stdout).unwrap();
            println!("wipe, {case}, {words} words: result, places off the stack, on it: {}", line.trim());
            let n: Vec<i32> = line.split_whitespace().map(|s| s.parse().unwrap()).collect();
            assert_eq!(n[0] == -2, case == "small", "{case}: {line}");
            if case == "control" {
                assert!(n[1] >= 1, "the scan does not find a planted copy: it proves nothing");
            } else if n[1] != 0 {
                left.push(format!("{case}, {words} words: {} places", n[1]));
            }
        }
    }
    assert!(left.is_empty(), "passwords left in memory: {left:?}");
}

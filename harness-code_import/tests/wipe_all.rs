//! As wipe.rs, for files of many codes, for short secrets, and for a secret in
//! every place an export can have one: ../wipe/all.c. macOS and Linux.
#![cfg(any(target_os = "macos", target_os = "linux"))]

use std::{path::Path, process::Command};

/// Each case, and the result it must have: a frame (0), too little room (-2),
/// none (-1), or a refused file's one byte (1).
const CASES: [(&str, i32); 23] = [
    ("links", 0), ("links_small", -2), ("links_twice", 0), ("link_settings", 0), ("link_names", 0), ("link_label", 0), ("link_replaced", 0), ("link_not_text", 0), ("aegis", 0), ("aegis_settings", 0),
    ("two_fas", 0), ("two_fas_settings", 0), ("encrypted", 1), ("ente", 1), ("transfer", 0), ("transfer_file", 0), ("transfer_names", 0),
    ("transfer_cut", 1), ("plan", 0), ("plan_cut", -1), ("plan_cut_names", -1), ("plan_long", -1), ("control", 0),
];

#[test]
fn blood_leaves_no_secret_in_memory() {
    let out = Path::new(env!("CARGO_TARGET_TMPDIR")).join(format!("wipe-ci-{}", std::process::id()));
    std::fs::create_dir_all(&out).unwrap();
    let source = Path::new(env!("CARGO_MANIFEST_DIR")).join("wipe/all.c");
    let (program, lib) = vb_kit::wipe_program("code_import", &source, &[], &out).unwrap();
    let (mut left, mut on_stack) = (vec![], 0);
    for length in ["16", "40"] {
        for (case, want) in CASES {
            let ran = Command::new(&program).arg(&lib).args([case, length]).output().unwrap();
            assert!(ran.status.success(), "{case}: {:?}", ran.status);
            let line = String::from_utf8(ran.stdout).unwrap();
            let n: Vec<i32> = line.split_whitespace().map(|s| s.parse().unwrap()).collect();
            assert!(if want == 0 { n[0] > 1 } else { n[0] == want }, "{case}: result {}", n[0]);
            if case == "control" {
                assert!(n[1] >= 1, "the scan does not find a planted copy: it proves nothing");
                continue;
            }
            // The stack is told and not counted.
            on_stack += (n[2] > 0) as usize;
            if n[1] != 0 {
                left.push(format!("{case}, {length} letters: {} places", n[1]));
            }
        }
    }
    let _ = std::fs::remove_dir_all(&out);
    println!("wipe: {} cases, {} left something off the stack, {on_stack} on it; the planted copies were found", 2 * (CASES.len() - 1), left.len());
    assert!(left.is_empty(), "secrets left in memory:\n{}", left.join("\n"));
}

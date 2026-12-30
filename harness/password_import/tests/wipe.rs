//! No secret is left in memory by the Blood library once the caller has wiped
//! its own buffers: tests/wipe.c. macOS and Linux.
#![cfg(any(target_os = "macos", target_os = "linux"))]

use std::{path::Path, process::Command};

/// Each case, and the result it must have: a frame (0), too little room (-2),
/// none (-1), or a refused file's one byte (1).
const CASES: [(&str, i32); 25] = [
    ("read", 0), ("read_small", -2), ("read_keeper", 0), ("read_no_columns", 1), ("read_empty", 1), ("read_not_text", 1), ("ask", 0), ("ask_small", -2), ("ask_cut", -1),
    ("ask_long", -1), ("plan", 0), ("plan_small", -2), ("plan_notes", 0), ("plan_known", 0), ("plan_known_notes", 0), ("plan_repeated", 0), ("plan_vault_twice", 0),
    ("plan_cut_answers", -1), ("plan_long_answers", -1), ("plan_cut_logins", -1), ("plan_long_logins", -1), ("not_in", 0), ("not_in_notes", 0), ("new_login", 0),
    ("new_login_small", -2),
];

#[test]
fn blood_leaves_no_secret_in_memory() {
    let out = Path::new(env!("CARGO_TARGET_TMPDIR")).join(format!("wipe-pi-{}", std::process::id()));
    std::fs::create_dir_all(&out).unwrap();
    let source = Path::new(env!("CARGO_MANIFEST_DIR")).join("tests/wipe.c");
    let (program, lib) = vb_kit::wipe_program("password_import", &source, &[], &out).unwrap();
    let (mut left, mut on_stack) = (vec![], 0);
    // 16 letters lie in a text itself, 40 in a block of their own.
    for length in ["16", "40"] {
        for (case, want) in [("control", 0), ("new_login_refused", -1)].into_iter().chain(CASES) {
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
    println!("wipe: {} cases, {} left something off the stack, {on_stack} on it; both planted copies found", 2 * (CASES.len() + 1), left.len());
    assert!(left.is_empty(), "secrets left in memory:\n{}", left.join("\n"));
}

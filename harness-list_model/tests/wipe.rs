//! What the Rust wipes of a list is not left in memory by the Blood library once the caller has wiped
//! its own buffers: tests/wipe.c. macOS and Linux.
#![cfg(any(target_os = "macos", target_os = "linux"))]

use std::{path::Path, process::Command};

/// Each case, and the result it must have: a frame (0), too little room (-2) or
/// none (-1). `cutN`: a list N bytes short, in its words, its last note's texts, a
/// file, a login.
const CASES: [(&str, i32); 29] = [
    ("view", 0), ("view_small", -2), ("view_name", 0), ("view_label", 0), ("view_username", 0), ("view_search", 0), ("view_search_number", 0), ("view_search_long", 0), ("files_found_long", 0), ("view_bad_ask", -1),
    ("view_cut_ask", -1), ("factors", 0), ("site", 0), ("pick", 0), ("passkeys", 0), ("folders", 0), ("files_in", 0), ("count_in", 0), ("files_found", 0), ("moved", 0),
    ("long", -1), ("cut1", -1), ("cut5", -1), ("cut40", -1), ("cut100", -1), ("cut180", -1), ("cut300", -1), ("cut400", -1), ("cut600", -1),
];

#[test]
fn blood_leaves_nothing_of_a_list_in_memory() {
    let out = Path::new(env!("CARGO_TARGET_TMPDIR")).join(format!("wipe-lm-{}", std::process::id()));
    std::fs::create_dir_all(&out).unwrap();
    let source = Path::new(env!("CARGO_MANIFEST_DIR")).join("tests/wipe.c");
    let (program, lib) = vb_kit::wipe_program("list_model", &source, &[], &out).unwrap();
    let (mut left, mut on_stack) = (vec![], 0);
    // 16 letters lie in a text itself, 40 in a block of their own.
    for length in ["16", "40"] {
        for (case, want) in [("control", 0)].into_iter().chain(CASES) {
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
    println!("wipe: {} cases, {} left something off the stack, {on_stack} on it; both planted copies found", 2 * CASES.len(), left.len());
    assert!(left.is_empty(), "secrets left in memory:\n{}", left.join("\n"));
}

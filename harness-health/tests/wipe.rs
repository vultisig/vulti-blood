//! No password is left in memory by the Blood library once the caller has
//! wiped its own buffers: tests/wipe.c. macOS and Linux.
#![cfg(any(target_os = "macos", target_os = "linux"))]

use std::{path::Path, process::Command};

/// Runs the check for each case, and gives the passwords it found left.
fn leaks(name: &str, cases: &[&str]) -> Vec<String> {
    let root = Path::new(env!("CARGO_MANIFEST_DIR"));
    // Each test builds into a folder of its own: they run side by side.
    let out = Path::new(env!("CARGO_TARGET_TMPDIR")).join(name);
    std::fs::create_dir_all(&out).unwrap();
    let Some((program, lib)) = vb_kit::wipe_program("health", &root.join("tests/wipe.c"), &[], &out) else {
        return Vec::new();
    };
    let mut left = Vec::new();
    // 16 letters lie in a text itself, 40 in a block of their own.
    for length in ["16", "40"] {
        for &case in cases {
            let ran = Command::new(&program).arg(&lib).args([case, length]).output().unwrap();
            assert!(ran.status.success(), "{case}: {:?}", ran.status);
            let line = String::from_utf8(ran.stdout).unwrap();
            println!("wipe, {case}, {length} letters: {}", line.trim());
            let n: Vec<i32> = line.split_whitespace().map(|s| s.parse().unwrap()).collect();
            assert_eq!(n[0] == -1, case.starts_with("refused"), "{case}: {line}");
            if case == "control" {
                assert!(n[1] >= 1, "the scan does not find a planted copy: it proves nothing");
                continue;
            }
            // The stack (n[2], n[4]) is told and not counted.
            for (what, found) in [("password", n[1]), ("past password", n[3])] {
                if found != 0 {
                    left.push(format!("{case}, {length} letters, {what}: {found} places"));
                }
            }
        }
    }
    left
}

#[test]
fn blood_leaves_no_password_in_memory() {
    let cases = ["control", "breach_prefix", "breach_count", "estimate_bits", "breach_prefixes", "analyze", "analyze_with_usage", "refused", "refused_ranges"];
    let left = leaks("plain", &cases);
    assert!(left.is_empty(), "passwords left in memory:\n{}", left.join("\n"));
}

/// Written with an escape (`\n`), which `std.json.Doc` left whole in freed
/// memory; the module's own reader (sjson.blood) does not. Every other escape:
/// tests/escaped.rs.
#[test]
fn blood_leaves_no_escaped_password_in_memory() {
    let left = leaks("escaped", &["control", "escaped"]);
    assert!(left.is_empty(), "passwords left in memory:\n{}", left.join("\n"));
}

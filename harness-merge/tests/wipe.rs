//! No secret of an entry is left in memory by the Blood library once the
//! caller has wiped its own buffers: tests/wipe.c. macOS and Linux.
#![cfg(any(target_os = "macos", target_os = "linux"))]

use std::{path::Path, process::Command};

/// Runs the check for each case, and gives the secrets it found left.
fn leaks(cases: &[&str]) -> Vec<String> {
    let root = Path::new(env!("CARGO_MANIFEST_DIR"));
    let out = Path::new(env!("CARGO_TARGET_TMPDIR"));
    // Each test builds into a folder of its own: they run side by side.
    let out = out.join(format!("wipe-{}", cases.len()));
    std::fs::create_dir_all(&out).unwrap();
    let Some((program, lib)) = vb_kit::wipe_program("merge", &root.join("tests/wipe.c"), &[], &out) else {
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
            let words: Vec<&str> = line.split_whitespace().collect();
            let result: i32 = words[0].parse().unwrap();
            match case {
                "refused" | "refused_late" => assert_eq!(result, -1, "{case}"),
                "small" => assert_eq!(result, -2, "{case}"),
                _ => assert!(result > 0, "{case}: {line}"),
            }
            // A secret, the places off the stack that hold it, and on it.
            let found: Vec<(&str, i32)> = words[1..].chunks(3).map(|c| (c[0], c[1].parse().unwrap())).collect();
            assert!(!found.is_empty());
            if case == "control" {
                assert!(found.iter().any(|&(name, n)| name == "password" && n >= 1), "the scan does not find a planted copy: it proves nothing");
                continue;
            }
            for (name, n) in found {
                // Known, not the core's: `maps` in merge.blood copies the names of an item's
                // fields to compare two entries, and frees the copies as they are. The core
                // compares in place (reports/mac/older/merge.md, "Wipes, added later").
                let compared = ["many", "combine", "stamped", "versions"].contains(&case);
                if name == "item_field_name" && length == "16" && compared {
                    assert!(n > 0, "{case}: the copies are gone: take this exception out");
                    continue;
                }
                if n != 0 {
                    left.push(format!("{case}, {length} letters, {name}: {n} places"));
                }
            }
        }
    }
    left
}

/// The stack is told and not counted: a text of up to 23 bytes lies in place
/// in a frame (blood/merge/HARDENING.md, "Wiping").
#[test]
fn blood_leaves_no_secret_in_memory() {
    let left = leaks(&["control", "entry", "refused", "refused_late", "small", "stamp", "compact", "stamped", "versions", "many", "combine"]);
    assert!(left.is_empty(), "secrets left in memory:\n{}", left.join("\n"));
}

/// Written with an escape (`\n`), which `std.json.Doc` left whole in freed
/// memory; the module's own reader (sjson.blood) does not. Every other escape:
/// tests/escaped.rs.
#[test]
fn blood_leaves_no_escaped_secret_in_memory() {
    let left = leaks(&["control", "escaped"]);
    assert!(left.is_empty(), "secrets left in memory:\n{}", left.join("\n"));
}

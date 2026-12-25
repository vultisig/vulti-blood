//! Nothing of a login is left in memory by the Blood library once the caller
//! has wiped its own buffers. The Rust side's twin is vulti-core's
//! tests/csv_wipe.rs.
#![cfg(any(target_os = "macos", target_os = "linux"))]

use std::{path::Path, process::Command};

#[test]
fn blood_leaves_nothing_in_memory() {
    let root = Path::new(env!("CARGO_MANIFEST_DIR"));
    let out = Path::new(env!("CARGO_TARGET_TMPDIR"));
    let Some((program, lib)) = vb_kit::wipe_program("csv", &root.join("tests/wipe.c"), &[], out) else {
        return;
    };
    for (case, result, left) in [
        ("control", 1..i32::MAX, 1),
        ("ok", 1..i32::MAX, 0),
        ("small", -2..-1, 0),
        ("bad", -1..0, 0),
    ] {
        let out = Command::new(&program)
            .arg(&lib)
            .arg(case)
            .output()
            .unwrap();
        assert!(out.status.success(), "{:?}", out.status);
        let line = String::from_utf8(out.stdout).unwrap();
        println!("wipe, {case}: result, copies left: {}", line.trim());
        let n: Vec<i32> = line
            .split_whitespace()
            .map(|s| s.parse().unwrap())
            .collect();
        assert!(result.contains(&n[0]), "{case}: {line}");
        assert_eq!(n[1], left, "{case}");
    }
}

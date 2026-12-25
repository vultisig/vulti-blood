//! Nothing of a picture key is left in memory by the Blood library, once the
//! caller has wiped its own buffers, but for what the stacks still hold
//! (Blood cannot wipe a stack). The Rust side's twin is vulti-core's
//! tests/picture_key_wipe.rs.
#![cfg(any(target_os = "macos", target_os = "linux"))]

use std::{path::Path, process::Command};

#[test]
fn blood_leaves_nothing_in_memory() {
    let root = Path::new(env!("CARGO_MANIFEST_DIR"));
    let out = Path::new(env!("CARGO_TARGET_TMPDIR"));
    let Some((program, lib)) = vb_kit::wipe_program("picture_key", &root.join("tests/wipe.c"), &[], out) else { return };
    for (case, left) in [("control", 1), ("ok", 0)] {
        let out = Command::new(&program)
            .arg(&lib)
            .arg(case)
            .output()
            .unwrap();
        assert!(out.status.success(), "{case}: {:?}", out.status);
        let said = String::from_utf8(out.stdout).unwrap();
        println!("wipe, {case}: copies outside the stacks/on them: {}", said.trim().replace('\n', ", "));
        let n: Vec<i32> = said
            .lines()
            .map(|l| l.split([' ', '/']).nth(1).unwrap().parse().unwrap())
            .collect();
        assert_eq!(n, [left; 5], "{case}");
    }
}

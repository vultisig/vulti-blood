//! Nothing of a picture key is left in memory by the Blood library, once the
//! caller has wiped its own buffers, but for what the stacks still hold
//! (Blood cannot wipe a stack). The Rust side's twin is vulti-core's
//! tests/picture_key_wipe.rs.
#![cfg(target_os = "macos")]

use std::{path::Path, process::Command};
use vb_picture_key::api::Blood;

#[test]
fn blood_leaves_nothing_in_memory() {
    let Some(_) = Blood::load_or_skip() else { return };
    let root = Path::new(env!("CARGO_MANIFEST_DIR"));
    let program = Path::new(env!("CARGO_TARGET_TMPDIR")).join("picture_key-wipe");
    let mut cc = Command::new("cc");
    cc.args(["-O1", "-Wall", "-o"]).arg(&program).arg(root.join("tests/wipe.c"));
    assert!(cc.status().unwrap().success());
    for (case, left) in [("control", 1), ("ok", 0)] {
        let out = Command::new(&program)
            .arg(root.join("../target/blood/libvb_picture_key.dylib"))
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

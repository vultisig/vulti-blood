//! The Blood port leaves no copy of a secret behind: builds and runs
//! ../wipe/check.c, which scans its process's memory after every call. macOS
//! only. (The Rust reference has its own test, vulti-core's
//! code_import_wipe.rs.)
#![cfg(target_os = "macos")]

use std::path::Path;
use std::process::Command;

#[test]
fn the_blood_port_leaves_no_copy_of_a_secret() {
    let here = Path::new(env!("CARGO_MANIFEST_DIR"));
    let out = Path::new(env!("CARGO_TARGET_TMPDIR"));
    let watch = out.join("libwatch-code_import.dylib");
    let built = Command::new("cc").args(["-Wall", "-O1", "-dynamiclib", "-o"]).arg(&watch).arg(here.join("wipe/watch.c")).status();
    assert!(built.expect("cc runs").success());
    let Some((check, lib)) = vb_kit::wipe_program("code_import", &here.join("wipe/check.c"), &[watch.as_os_str()], out) else {
        return;
    };
    let ran = Command::new(&check).arg(&lib).env("DYLD_INSERT_LIBRARIES", &watch).output().expect("check runs");
    let said = String::from_utf8_lossy(&ran.stdout);
    println!("{said}");
    assert!(said.contains("control: a planted copy is found"), "the scan finds nothing: it proves nothing");
    assert!(ran.status.success() && said.lines().count() == 24, "a copy was left, or a call went wrong");
}

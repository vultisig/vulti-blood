//! The Blood port leaves no copy of a secret behind: builds and runs
//! ../wipe/check.c, which scans its process's memory after every call. macOS
//! only. (The Rust reference has its own test, vulti-core's totp_wipe.rs.)
#![cfg(target_os = "macos")]

use std::path::Path;
use std::process::Command;

#[test]
fn the_blood_port_leaves_no_copy_of_a_secret() {
    let here = Path::new(env!("CARGO_MANIFEST_DIR"));
    let lib = here.join("../target/blood/libvb_totp.dylib");
    if !lib.exists() {
        assert!(std::env::var_os("VB_REQUIRE_BLOOD").is_none(), "no Blood library: scripts/build-blood.sh totp");
        eprintln!("skipped: no Blood library");
        return;
    }
    let out = Path::new(env!("CARGO_TARGET_TMPDIR"));
    let (watch, check) = (out.join("libwatch.dylib"), out.join("check"));
    let cc = |args: &[&std::ffi::OsStr]| {
        assert!(Command::new("cc").args(["-Wall", "-O1", "-o"]).args(args).status().expect("cc runs").success());
    };
    cc(&[watch.as_ref(), "-dynamiclib".as_ref(), here.join("wipe/watch.c").as_ref()]);
    cc(&[check.as_ref(), here.join("wipe/check.c").as_ref(), watch.as_ref()]);
    let ran = Command::new(&check).arg(&lib).env("DYLD_INSERT_LIBRARIES", &watch).output().expect("check runs");
    let said = String::from_utf8_lossy(&ran.stdout);
    println!("{said}");
    assert!(ran.status.success() && said.lines().count() == 17, "a copy was left, or a call went wrong");
}

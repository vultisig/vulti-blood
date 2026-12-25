//! The reference is a copy (src/reference/): each file is byte for byte
//! the one at the pinned commit of the local Vulti clone (`VULTI_CLONE`, else ../vulti; the last of its
//! branch harden-picture; the port before that was of 336499a3). Skipped, with a
//! note, where that clone is not there.

use std::process::Command;

const PIN: &str = "bcfd1b8d1d4250e16a5e9542cff257dbc7de01d1";
const FILES: [&str; 5] = ["mod.rs", "hidden/image.rs", "hidden/fft.rs", "hidden/conv.rs", "hidden/par.rs"];

#[test]
fn the_copy_is_the_pinned_source() {
    let root = vb_kit::repo_root();
    let clone = std::env::var_os("VULTI_CLONE").map_or(root.join("../vulti"), Into::into);
    if !clone.is_dir() {
        println!("{} is not there: skipped", clone.display());
        return;
    }
    for f in FILES {
        let out = Command::new("git")
            .arg("-C")
            .arg(&clone)
            .args(["show", &format!("{PIN}:crates/vulti-core/src/picture/{f}")])
            .output()
            .expect("git runs");
        assert!(out.status.success(), "git show {f}");
        let copy = std::fs::read(root.join("harness-picture/src/reference").join(f)).expect(f);
        assert!(copy == out.stdout, "{f} differs from the pin");
    }
}

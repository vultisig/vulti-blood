//! The reference is a copy (src/reference/): each file is byte for byte
//! the one at the pinned commit of the local Vulti clone (`VULTI_CLONE`, else ../vulti; Vulti's main;
//! the port before the hardening was of 336499a3). Where that clone
//! is not there the test fails, unless VB_ALLOW_SKIP=1 says to pass over it.

use std::process::Command;

const PIN: &str = "3f6bfc16e1a3f8523e2858d2e237a0acfd4f8ab8";
const FILES: [&str; 5] = ["mod.rs", "hidden/image.rs", "hidden/fft.rs", "hidden/conv.rs", "hidden/par.rs"];

#[test]
fn the_copy_is_the_pinned_source() {
    let root = vb_kit::repo_root();
    let clone = std::env::var_os("VULTI_CLONE").map_or(root.join("../vulti"), Into::into);
    if !clone.is_dir() {
        // A test that checked nothing must not look like one that passed (as harness-picture_gallery's does not).
        assert!(
            std::env::var("VB_ALLOW_SKIP").as_deref() == Ok("1"),
            "no Vulti clone at {}: nothing was checked (scripts/check.sh makes one; VB_ALLOW_SKIP=1 to pass over it)",
            clone.display()
        );
        println!("SKIPPED: {} is not there", clone.display());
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

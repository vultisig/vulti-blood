//! The reference is a copy (src/reference/): each file is byte for byte
//! the one at the pinned commit of the local Vulti clone (`VULTI_CLONE`, else ../vulti; the last of its
//! branch harden-picture_gallery; the port before that was of 336499a3).

use std::process::Command;

const PIN: &str = "b373506d43521263cec6e7f9e4013fa96e070d77";
const FILES: [&str; 5] = ["mod.rs", "hidden/image.rs", "hidden/par.rs", "hidden/gallery.rs", "hidden/attack.rs"];

#[test]
fn the_copy_is_the_pinned_source() {
    let root = vb_kit::repo_root();
    let clone = std::env::var_os("VULTI_CLONE").map_or(root.join("../vulti"), Into::into);
    if !clone.is_dir() {
        vb_picture_gallery::may_skip("no Vulti clone beside this repository");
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
        let copy = std::fs::read(root.join("harness-picture_gallery/src/reference").join(f)).expect(f);
        assert!(copy == out.stdout, "{f} differs from the pin");
    }
}

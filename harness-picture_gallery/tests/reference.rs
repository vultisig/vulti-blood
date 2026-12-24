//! The reference is a copy (src/reference/): each file is byte for byte
//! the one at the pinned commit of the local Vulti clone. Skipped, with a
//! note, where that clone is not there.

use std::process::Command;

const PIN: &str = "336499a3f89d4d6bc3a84789e0e01a0dee2b19cf";
const FILES: [&str; 5] = ["mod.rs", "hidden/image.rs", "hidden/par.rs", "hidden/gallery.rs", "hidden/attack.rs"];

#[test]
fn the_copy_is_the_pinned_source() {
    let root = vb_kit::repo_root();
    let clone = root.join("../vulti-new");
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
        let copy = std::fs::read(root.join("harness-picture_gallery/src/reference").join(f)).expect(f);
        assert!(copy == out.stdout, "{f} differs from the pin");
    }
}

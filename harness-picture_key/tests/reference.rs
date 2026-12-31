//! The reference is a copy (src/reference/): each file is byte for byte
//! the one at the pinned commit of the local Vulti clone (`VULTI_CLONE`, else ../vulti; Vulti's main;
//! the port before the hardening was of 336499a3). Where that clone
//! is not there the test fails, unless VB_ALLOW_SKIP=1 says to pass over it.

use std::process::Command;

const PIN: &str = "3f6bfc16e1a3f8523e2858d2e237a0acfd4f8ab8";
const FILES: [&str; 11] = [
    "mod.rs", "hidden/mod.rs", "hidden/attack.rs", "hidden/conv.rs", "hidden/embed.rs", "hidden/fft.rs",
    "hidden/gallery.rs", "hidden/image.rs", "hidden/par.rs", "hidden/read.rs", "hidden/tests.rs",
];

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
        let copy = std::fs::read(root.join("harness-picture_key/src/reference").join(f)).expect(f);
        assert!(copy == out.stdout, "{f} differs from the pin");
    }
}

/// The Blood files copied from the other packages are the ones README.md
/// records: each table row's hash is the copy's git blob.
#[test]
fn the_blood_copies_are_the_recorded_blobs() {
    let dir = vb_kit::repo_root().join("blood/picture_key");
    let readme = std::fs::read_to_string(dir.join("README.md")).unwrap();
    let mut n = 0;
    for row in readme.lines().filter(|l| l.starts_with("| `")) {
        let cells: Vec<&str> = row.split('`').collect();
        let out = Command::new("git").arg("hash-object").arg(dir.join(cells[1])).output().expect("git runs");
        assert_eq!(String::from_utf8_lossy(&out.stdout).trim(), cells[3], "{}", cells[1]);
        n += 1;
    }
    assert_eq!(n, 9);
}

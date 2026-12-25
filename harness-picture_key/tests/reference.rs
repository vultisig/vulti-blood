//! The reference is a copy (src/reference/): each file is byte for byte
//! the one at the pinned commit of the local Vulti clone (`VULTI_CLONE`, else ../vulti; the last of its
//! branch harden-picture_key; the port before that was of 336499a3). Skipped, with a
//! note, where that clone is not there.

use std::process::Command;

const PIN: &str = "1b34077a7e54a5e831b5c43cefd87f61309b57d2";
const FILES: [&str; 11] = [
    "mod.rs", "hidden/mod.rs", "hidden/attack.rs", "hidden/conv.rs", "hidden/embed.rs", "hidden/fft.rs",
    "hidden/gallery.rs", "hidden/image.rs", "hidden/par.rs", "hidden/read.rs", "hidden/tests.rs",
];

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

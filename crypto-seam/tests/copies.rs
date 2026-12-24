//! The modules' copies of the wrappers (and of the reader and the entry they
//! use) are the source: scripts/sync-cryp.sh.

#[test]
fn every_copy_is_the_source() {
    let root = std::path::Path::new(env!("CARGO_MANIFEST_DIR")).join("..");
    let run = std::process::Command::new(root.join("scripts/sync-cryp.sh")).arg("--check").output().expect("sh runs");
    assert!(run.status.success(), "{}", String::from_utf8_lossy(&run.stderr));
}

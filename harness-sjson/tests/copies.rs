//! The modules' copies of the reader are the source (scripts/sync-sjson.sh).

#[test]
fn every_copy_is_the_source() {
    let run = std::process::Command::new(vb_kit::repo_root().join("scripts/sync-sjson.sh")).arg("--check").output().expect("sh runs");
    assert!(run.status.success(), "{}", String::from_utf8_lossy(&run.stderr));
}

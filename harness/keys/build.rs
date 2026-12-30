//! Links the TEST-MODE Blood library harness/keys/build-blood.sh made: the
//! package's own exports (vk_*) and the ones over a seeded stream (vkt_*).
//! tests/release.rs looks at the other library, the one without test mode.
use std::path::PathBuf;

fn main() {
    let dir = std::env::var("VK_BLOOD_LIB_DIR").map(PathBuf::from).unwrap_or_else(|_| {
        PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("../../target/m-keys/blood-test")
    });
    let lib = dir.join("libvk_keys_test.a");
    assert!(lib.exists(), "{} is missing: run harness/keys/build-blood.sh first", lib.display());
    println!("cargo:rustc-link-search=native={}", dir.display());
    println!("cargo:rustc-link-lib=static=vk_keys_test");
    println!("cargo:rerun-if-changed={}", lib.display());
    println!("cargo:rerun-if-env-changed=VK_BLOOD_LIB_DIR");
}

//! Links the Blood library build-blood.sh made (a static library, so the
//! benchmark calls both sides the same way).
use std::path::PathBuf;

fn main() {
    let dir = std::env::var("VPK_BLOOD_LIB_DIR").map(PathBuf::from).unwrap_or_else(|_| {
        PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("../target/m-passkey/blood")
    });
    let lib = dir.join("libvpk_passkey.a");
    assert!(lib.exists(), "{} is missing: run harness-passkey/build-blood.sh first", lib.display());
    println!("cargo:rustc-link-search=native={}", dir.display());
    println!("cargo:rustc-link-lib=static=vpk_passkey");
    println!("cargo:rerun-if-changed={}", lib.display());
    println!("cargo:rerun-if-env-changed=VPK_BLOOD_LIB_DIR");
}

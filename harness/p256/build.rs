//! Links the Blood library build-blood.sh made (a static library, so the
//! benchmark calls both sides the same way).
use std::path::PathBuf;

fn main() {
    let dir = std::env::var("VP_BLOOD_LIB_DIR").map(PathBuf::from).unwrap_or_else(|_| {
        PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("../../target/m-p256/blood")
    });
    let lib = dir.join("libvp_p256.a");
    assert!(lib.exists(), "{} is missing: run harness/p256/build-blood.sh first", lib.display());
    println!("cargo:rustc-link-search=native={}", dir.display());
    println!("cargo:rustc-link-lib=static=vp_p256");
    println!("cargo:rerun-if-changed={}", lib.display());
    println!("cargo:rerun-if-env-changed=VP_BLOOD_LIB_DIR");
}

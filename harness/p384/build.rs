//! Links the Blood library build-blood.sh made (a static library, so the
//! benchmark calls both sides the same way).
use std::path::PathBuf;

fn main() {
    let dir = std::env::var("VQ_BLOOD_LIB_DIR").map(PathBuf::from).unwrap_or_else(|_| {
        PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("../../target/m-p384/blood")
    });
    let lib = dir.join("libvq_p384.a");
    assert!(lib.exists(), "{} is missing: run harness/p384/build-blood.sh first", lib.display());
    println!("cargo:rustc-link-search=native={}", dir.display());
    println!("cargo:rustc-link-lib=static=vq_p384");
    println!("cargo:rerun-if-changed={}", lib.display());
    println!("cargo:rerun-if-env-changed=VQ_BLOOD_LIB_DIR");
}

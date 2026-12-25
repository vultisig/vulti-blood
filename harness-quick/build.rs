//! Links the Blood library build-blood.sh made.
use std::path::PathBuf;

fn main() {
    let dir = std::env::var("VQ_BLOOD_LIB_DIR").map(PathBuf::from).unwrap_or_else(|_| {
        PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("../target/m-quick/blood")
    });
    let lib = dir.join("libvq_quick.a");
    assert!(lib.exists(), "{} is missing: run harness-quick/build-blood.sh first", lib.display());
    println!("cargo:rustc-link-search=native={}", dir.display());
    println!("cargo:rustc-link-lib=static=vq_quick");
    println!("cargo:rerun-if-changed={}", lib.display());
    println!("cargo:rerun-if-env-changed=VQ_BLOOD_LIB_DIR");
}

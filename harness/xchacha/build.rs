//! Links the Blood library scripts/build.sh made (a static library, so the
//! benchmark calls both sides the same way).
use std::path::PathBuf;

fn main() {
    let dir = std::env::var("VX_BLOOD_LIB_DIR").map(PathBuf::from).unwrap_or_else(|_| {
        PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("../../target/m-xchacha/blood")
    });
    let lib = dir.join("libvx_xchacha.a");
    assert!(lib.exists(), "{} is missing: run harness/xchacha/build-blood.sh first", lib.display());
    println!("cargo:rustc-link-search=native={}", dir.display());
    println!("cargo:rustc-link-lib=static=vx_xchacha");
    println!("cargo:rerun-if-changed={}", lib.display());
    println!("cargo:rerun-if-env-changed=VX_BLOOD_LIB_DIR");
}

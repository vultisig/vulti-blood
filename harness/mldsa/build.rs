//! Links the Blood library build-blood.sh made (a static library, so the
//! benchmark calls both sides the same way). VD_BLOOD_LIB_DIR points at
//! another build (the deliberately broken copies of the report).
use std::path::PathBuf;

fn main() {
    let dir = std::env::var("VD_BLOOD_LIB_DIR").map(PathBuf::from).unwrap_or_else(|_| {
        PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("../../target/m-mldsa/blood/static")
    });
    let lib = dir.join("libvd_mldsa.a");
    assert!(lib.exists(), "{} is missing: run harness/mldsa/build-blood.sh first", lib.display());
    println!("cargo:rustc-link-search=native={}", dir.display());
    println!("cargo:rustc-link-lib=static=vd_mldsa");
    println!("cargo:rerun-if-changed={}", lib.display());
    println!("cargo:rerun-if-env-changed=VD_BLOOD_LIB_DIR");
}

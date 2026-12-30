// Links the Blood library built by ./build-blood.sh:
// ../../target/m-mlkem/blood/static/libvb_mlkem.a (or the directory in VB_MLKEM_LIB_DIR).
use std::path::PathBuf;

fn main() {
    println!("cargo:rerun-if-env-changed=VB_MLKEM_LIB_DIR");
    let dir = std::env::var("VB_MLKEM_LIB_DIR").map(PathBuf::from).unwrap_or_else(|_| {
        PathBuf::from(std::env::var("CARGO_MANIFEST_DIR").unwrap()).join("../../target/m-mlkem/blood/static")
    });
    let lib = dir.join("libvb_mlkem.a");
    assert!(lib.exists(), "{} is missing: run harness/mlkem/build-blood.sh first", lib.display());
    println!("cargo:rerun-if-changed={}", lib.display());
    println!("cargo:rustc-link-search=native={}", dir.display());
    println!("cargo:rustc-link-lib=static=vb_mlkem");
}

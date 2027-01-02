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
    vulti_core_dir();
}

/// Where cargo keeps the vulti-core this crate is built with, for the tests
/// that read the core's own fixture files (`env!("VULTI_CORE_DIR")`).
fn vulti_core_dir() {
    let cargo = std::env::var("CARGO").unwrap();
    let out = std::process::Command::new(cargo)
        .args(["metadata", "--format-version", "1", "--locked", "--offline", "--filter-platform"])
        .arg(std::env::var("TARGET").unwrap())
        .arg("--manifest-path")
        .arg(PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("Cargo.toml"))
        .output()
        .unwrap();
    assert!(out.status.success(), "cargo metadata: {}", String::from_utf8_lossy(&out.stderr));
    let text = String::from_utf8(out.stdout).unwrap();
    let end = text.find("/3f6bfc1/crates/vulti-core/Cargo.toml\"").expect("vulti-core in cargo metadata") + "/3f6bfc1/crates/vulti-core".len();
    let start = text[..end].rfind('"').unwrap() + 1;
    println!("cargo:rustc-env=VULTI_CORE_DIR={}", &text[start..end]);
    println!("cargo:rerun-if-changed=Cargo.lock");
}

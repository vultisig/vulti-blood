//! Links the Blood library build-blood.sh made (a static library, so the
//! benchmark calls both sides the same way).
use std::path::PathBuf;

fn main() {
    let dir = std::env::var("VK3_BLOOD_LIB_DIR").map(PathBuf::from).unwrap_or_else(|_| {
        PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("../../target/m-vault3/blood")
    });
    let lib = dir.join("libvk3_vault3.a");
    assert!(lib.exists(), "{} is missing: run harness/vault3/build-blood.sh first", lib.display());
    println!("cargo:rustc-link-search=native={}", dir.display());
    println!("cargo:rustc-link-lib=static=vk3_vault3");
    println!("cargo:rerun-if-changed={}", lib.display());
    println!("cargo:rerun-if-env-changed=VK3_BLOOD_LIB_DIR");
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
    let end = text.find("/crates/vulti-core/Cargo.toml\"").expect("vulti-core in cargo metadata") + "/crates/vulti-core".len();
    let start = text[..end].rfind('"').unwrap() + 1;
    println!("cargo:rustc-env=VULTI_CORE_DIR={}", &text[start..end]);
    // vault3.rs and group.rs are private to the core. The files themselves,
    // unchanged, are compiled into this crate as modules (src/lib.rs).
    let out = PathBuf::from(std::env::var("OUT_DIR").unwrap()).join("core_mods.rs");
    let src = format!("{}/src", &text[start..end]);
    std::fs::write(out, format!("#[path = \"{src}/group.rs\"]\npub mod group;\n#[path = \"{src}/vault3.rs\"]\npub mod vault3;\n")).unwrap();
    println!("cargo:rerun-if-changed=Cargo.lock");
}

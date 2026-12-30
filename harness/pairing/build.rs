//! Links the Blood library build-blood.sh made (a static library, so the
//! benchmark calls both sides the same way).
use std::path::PathBuf;

fn main() {
    let dir = std::env::var("VPR_BLOOD_LIB_DIR").map(PathBuf::from).unwrap_or_else(|_| {
        PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("../../target/m-pairing/blood")
    });
    let lib = dir.join("libvpr_pairing.a");
    assert!(lib.exists(), "{} is missing: run harness/pairing/build-blood.sh first", lib.display());
    println!("cargo:rustc-link-search=native={}", dir.display());
    println!("cargo:rustc-link-lib=static=vpr_pairing");
    println!("cargo:rerun-if-changed={}", lib.display());
    println!("cargo:rerun-if-env-changed=VPR_BLOOD_LIB_DIR");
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
    // group.rs is a private module of the core, and pairing.rs keeps its
    // state private. Both FILES are compiled into this crate too: group.rs as
    // it is, pairing.rs with the functions of src/peek.rs added at its end,
    // which read the state and set a session's counters. What is compared
    // with Blood is the core itself wherever this is not needed.
    let out = PathBuf::from(std::env::var("OUT_DIR").unwrap());
    let src = format!("{}/src", &text[start..end]);
    let peek = concat!(env!("CARGO_MANIFEST_DIR"), "/src/peek.rs");
    std::fs::write(out.join("pairing_copy.rs"), std::fs::read_to_string(format!("{src}/pairing.rs")).unwrap() + &std::fs::read_to_string(peek).unwrap()).unwrap();
    std::fs::write(out.join("mods.rs"), format!("#[path = \"{src}/group.rs\"]\n#[allow(dead_code)]\npub mod group;\n#[path = \"{}/pairing_copy.rs\"]\n#[allow(dead_code)]\npub mod pairing_copy;\n", out.display())).unwrap();
    println!("cargo:rerun-if-changed={peek}");
    println!("cargo:rerun-if-changed=Cargo.lock");
}

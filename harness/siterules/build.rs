//! Links the Blood library build-blood.sh made, and gives lib.rs the text of
//! vulti-core's sites.rs, for the functions it keeps private.
use std::path::PathBuf;

fn main() {
    let here = PathBuf::from(env!("CARGO_MANIFEST_DIR"));
    let dir = std::env::var("VS_BLOOD_LIB_DIR").map_or_else(|_| here.join("../../target/m-siterules/blood"), PathBuf::from);
    let lib = dir.join("libvs_sites.a");
    assert!(lib.exists(), "{} is missing: run harness/siterules/build-blood.sh first", lib.display());
    println!("cargo:rustc-link-search=native={}", dir.display());
    println!("cargo:rustc-link-lib=static=vs_sites");
    println!("cargo:rerun-if-changed={}", lib.display());
    println!("cargo:rerun-if-env-changed=VS_BLOOD_LIB_DIR");
    println!("cargo:rerun-if-changed=Cargo.lock");

    let out = std::process::Command::new(std::env::var("CARGO").unwrap())
        .args(["metadata", "--format-version", "1", "--locked", "--offline", "--filter-platform"])
        .arg(std::env::var("TARGET").unwrap())
        .arg("--manifest-path")
        .arg(here.join("Cargo.toml"))
        .output()
        .unwrap();
    assert!(out.status.success(), "cargo metadata: {}", String::from_utf8_lossy(&out.stderr));
    let text = String::from_utf8(out.stdout).unwrap();
    let end = text.find("/crates/vulti-core/Cargo.toml\"").expect("vulti-core in cargo metadata") + "/crates/vulti-core".len();
    let core = PathBuf::from(&text[text[..end].rfind('"').unwrap() + 1..end]);
    let source = std::fs::read_to_string(core.join("src/sites.rs")).unwrap();
    // A file that is included cannot begin with a description of itself.
    let source: String = source.lines().filter(|l| !l.starts_with("//!")).map(|l| l.to_owned() + "\n").collect();
    std::fs::write(PathBuf::from(std::env::var("OUT_DIR").unwrap()).join("sites.rs"), source).unwrap();
}

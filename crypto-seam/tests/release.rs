//! The library that ships has the functions of seam/crypto.h, no others, and
//! nothing of the test mode. macOS and Linux (`nm`).
#![cfg(any(target_os = "macos", target_os = "linux"))]

use std::path::Path;
use std::process::Command;

fn declared(test_mode: bool) -> Vec<String> {
    let header = include_str!("../../seam/crypto.h");
    let (ship, test) = header.split_once("#ifdef VC_TEST_MODE").unwrap();
    let text = if test_mode { test } else { ship };
    let mut names: Vec<String> = text
        .lines()
        .filter_map(|l| l.strip_prefix("int64_t vc_"))
        .map(|l| format!("vc_{}", l.split('(').next().unwrap()))
        .collect();
    names.sort();
    names
}

#[test]
fn a_build_without_the_feature_has_no_test_mode() {
    let root = Path::new(env!("CARGO_MANIFEST_DIR"));
    // A target of its own, so that no feature of this build gets into it.
    let target = Path::new(env!("CARGO_TARGET_TMPDIR")).join("ship");
    let built = Command::new(env!("CARGO"))
        .args(["build", "--offline", "--release", "--lib", "-j", "6", "--manifest-path"])
        .arg(root.join("Cargo.toml"))
        .env("CARGO_TARGET_DIR", &target)
        .status()
        .unwrap();
    assert!(built.success());
    // Mach-O's names have an underscore before them, ELF's have none.
    let (args, lib, before): (&[&str], _, _) = if cfg!(target_os = "macos") {
        (&["-gU"], "libvulti_crypto.dylib", " _")
    } else {
        (&["-D", "--defined-only"], "libvulti_crypto.so", " T ")
    };
    let nm = Command::new("nm").args(args).arg(target.join("release").join(lib)).output().unwrap();
    let mut names: Vec<String> = String::from_utf8(nm.stdout)
        .unwrap()
        .lines()
        .filter_map(|l| l.split(before).nth(1))
        .filter(|n| n.starts_with("vc_"))
        .map(str::to_owned)
        .collect();
    names.sort();
    assert_eq!(names, declared(false));
    assert!(declared(true).len() == 5 && declared(true).iter().all(|n| n.starts_with("vc_test_")));
}

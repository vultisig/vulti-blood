//! The large arrays that worked on a picture with a key in it are empty when
//! they are given back: such a picture is the key (wipe.rs looks for the key
//! itself, which these do not show). Linux with glibc alone: the library is
//! watched through its `free`.
#![cfg(all(target_os = "linux", target_env = "gnu"))]

use std::{path::Path, process::Command};
use vb_picture_key::api::{Blood, Case, Seam};
use vb_picture_key::gen::{self, Kind};
use vb_picture_key::picture::hidden::{self, attack, image::Gray, BOOST, DEFAULT};

extern "C" {
    fn dlsym(handle: *mut std::ffi::c_void, name: *const std::ffi::c_char) -> *mut std::ffi::c_void;
}

/// The test, in a process that the watcher is loaded into.
#[test]
fn nothing_large_is_given_back_full() {
    if std::env::var_os("VB_GIVEN_BACK").is_none() {
        let so = Path::new(env!("CARGO_TARGET_TMPDIR")).join("given_back.so");
        let c = Path::new(env!("CARGO_MANIFEST_DIR")).join("tests/given_back.c");
        let built = Command::new("cc").args(["-O2", "-shared", "-fPIC", "-o"]).arg(&so).arg(c).status().unwrap();
        assert!(built.success());
        let ran = Command::new(std::env::current_exe().unwrap())
            .args(["--exact", "nothing_large_is_given_back_full", "--nocapture"])
            .env("LD_PRELOAD", &so)
            .env("VB_GIVEN_BACK", "1")
            .status()
            .unwrap();
        assert!(ran.success());
        return;
    }
    let at = unsafe { dlsym(std::ptr::null_mut(), c"given_back".as_ptr()) };
    assert!(!at.is_null(), "the watcher is not loaded");
    let watch: extern "C" fn(i32) -> i32 = unsafe { std::mem::transmute(at) };
    let full = |f: &dyn Fn()| {
        watch(1);
        f();
        watch(0)
    };
    assert_eq!(full(&|| drop(std::hint::black_box(vec![7u8; 1 << 20]))), 1, "the watcher sees nothing");

    let Some(blood) = Blood::load_or_skip() else { return };
    let (w, h) = (2048, 1536);
    let marked = hidden::embed(&gen::picture(Kind::Photo, w, h, 1), w, h, &gen::key(1), &DEFAULT, &BOOST[4]);
    let g = Gray::from_rgba(&marked, w, h);
    // As read, smaller, larger (so shrunk first), and one with no key to find.
    let pictures = [
        ("saved", Gray::from_rgba(&marked, w, h)),
        ("shrunk", attack::shrink(&g, 900)),
        ("printed", attack::suite().remove(5).1(&g)),
        ("no key", Gray::from_rgba(&gen::picture(Kind::Photo, w, h, 1), w, h)),
    ];
    for (name, g) in &pictures {
        let c = Case::new("read_gray", vec![gen::image(g), gen::params(&DEFAULT)], vec![]);
        let n = full(&|| {
            blood.run(&c);
        });
        println!("{name}: {n} given back with something in them");
        // The seam's own copy of the picture it is handed.
        assert!(n <= 1, "{name}: {n}");
    }
}

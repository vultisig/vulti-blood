//! The library a build of blood/keys gives (target/m-keys/blood/libvk_keys.a)
//! has no test mode in it: no export over a seeded stream, no stream. The
//! test-mode library this crate links has, so the check can fail.

use std::path::PathBuf;
use std::process::Command;

fn lib(dir: &str, name: &str) -> PathBuf {
    PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("../target/m-keys").join(dir).join(name)
}

fn nm(path: &PathBuf, args: &[&str]) -> String {
    let out = Command::new("nm").args(args).arg(path).output().expect("nm");
    assert!(out.status.success(), "nm {}", path.display());
    String::from_utf8_lossy(&out.stdout).into_owned()
}

fn contains(hay: &[u8], needle: &[u8]) -> bool {
    hay.windows(needle.len()).any(|w| w == needle)
}

#[test]
fn the_release_library_has_no_test_mode() {
    let release = lib("blood", "libvk_keys.a");
    let test = lib("blood-test", "libvk_keys_test.a");
    let exports = |p: &PathBuf| -> Vec<String> {
        let mut v: Vec<String> = nm(p, &["-g"])
            .lines()
            .filter_map(|l| l.split_whitespace().collect::<Vec<_>>().try_into().ok())
            .filter(|[_, kind, name]: &[&str; 3]| *kind == "T" && name.starts_with("_vk"))
            .map(|[_, _, name]| name[1..].to_string())
            .collect();
        v.sort();
        v
    };
    let r = exports(&release);
    assert_eq!(
        r,
        [
            "vk_file_key_hex", "vk_hex_round", "vk_hkdf_key_hex", "vk_hkdf_key_hmac", "vk_hkdf_key_open", "vk_hkdf_tag",
            "vk_hmac", "vk_hmac_verify", "vk_open", "vk_pbkdf2", "vk_random", "vk_same", "vk_seal", "vk_sha256", "vk_stretch"
        ]
    );
    let t = exports(&test);
    assert!(t.iter().any(|n| n == "vkt_seal"), "the test-mode library has the seeded seal");
    // Not as a symbol of any kind, and not as a byte string.
    let all = nm(&release, &[]);
    for word in ["vkt_", "keys.stream", "stream.Stream", "stream.Broken", "stream.Fading", "keys.seam.test"] {
        assert!(!all.contains(word), "`{word}` is a symbol of the release library");
        assert!(!contains(&std::fs::read(&release).unwrap(), word.as_bytes()), "`{word}` is in the release library");
    }
    assert!(contains(&std::fs::read(&test).unwrap(), b"vkt_"), "the search finds it where it is");
    // Random bytes: getentropy, and no other generator of the C library.
    let undefined = nm(&release, &["-u"]);
    let names: Vec<&str> = undefined.lines().map(str::trim).collect();
    assert!(names.contains(&"_getentropy"));
    for other in ["_arc4random", "_arc4random_buf", "_rand", "_random", "_srand", "_srandom", "_drand48", "_SecRandomCopyBytes", "_CCRandomGenerateBytes", "_open", "_read"] {
        assert!(!names.contains(&other), "the release library imports {other}");
    }
    println!("release library: {} exports, none of test mode; imports getentropy and no other random source", r.len());
}

//! The library a build of blood/keys gives (target/m-keys/blood/libvk_keys.a)
//! has no test mode in it: no export over a seeded stream, no stream. The
//! test-mode library this crate links has, so the check can fail.

use std::path::PathBuf;
use std::process::Command;

fn lib(dir: &str, name: &str) -> PathBuf {
    PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("../../target/m-keys").join(dir).join(name)
}

fn nm(path: &PathBuf, args: &[&str]) -> String {
    let out = Command::new("nm").args(args).arg(path).output().expect("nm");
    assert!(out.status.success(), "nm {}", path.display());
    String::from_utf8_lossy(&out.stdout).into_owned()
}

/// Mach-O symbols carry a leading underscore, ELF ones do not.
const U: &str = if cfg!(target_os = "macos") { "_" } else { "" };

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
            .filter(|[_, kind, name]: &[&str; 3]| *kind == "T" && name.starts_with(&format!("{U}vk")))
            .map(|[_, _, name]| name[U.len()..].to_string())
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
    let names: Vec<&str> = undefined.lines().map(|l| l.trim().trim_start_matches("U ")).collect();
    assert!(names.contains(&&*format!("{U}getentropy")));
    for other in ["arc4random", "arc4random_buf", "rand", "random", "srand", "srandom", "drand48", "SecRandomCopyBytes", "CCRandomGenerateBytes", "getrandom"] {
        assert!(!names.contains(&&*format!("{U}{other}")), "the release library imports {other}");
    }
    // On Linux Blood's runtime itself imports open and read (it reads
    // /proc/self/maps, exe and environ), so there the check is that no
    // device is named; on the Mac, that neither is imported at all.
    if cfg!(target_os = "macos") {
        for other in ["_open", "_read"] {
            assert!(!names.contains(&other), "the release library imports {other}");
        }
    } else {
        assert!(!contains(&std::fs::read(&release).unwrap(), b"/dev/"), "the release library names a device");
    }
    println!("release library: {} exports, none of test mode; imports getentropy and no other random source", r.len());
}

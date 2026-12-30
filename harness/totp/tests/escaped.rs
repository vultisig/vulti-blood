//! No secret written with an escape is left in memory by the Blood library:
//! each kind of escape, short and long, with a planted copy to prove the scan
//! (vb_kit::escaped_leaks). macOS and Linux.
#![cfg(any(target_os = "macos", target_os = "linux"))]

use std::path::Path;
use vb_kit::EscapedCall;

#[test]
fn blood_leaves_no_escaped_secret_in_memory() {
    let calls = [
        EscapedCall { symbol: "vb_totp_code_at", shape: "at", json: r#"{"secret":"@","issuer":"","account":"","digits":6,"period":30,"fixed":true}"#, answers: false },
        EscapedCall { symbol: "vb_totp_code_at", shape: "at", json: r#"["@","","",6,30,"Sha1",0,false,true]"#, answers: false },
        EscapedCall { symbol: "vb_totp_is_owner_marker", shape: "one", json: r#"{"secret":"@","issuer":"@","account":"@","digits":6,"period":30,"fixed":true}"#, answers: true },
        EscapedCall { symbol: "vb_totp_is_owner_marker", shape: "one", json: r#"{"secret":"MY","issuer":"","account":"","digits":6,"period":30,"x":"@","y":"\ud800"}"#, answers: true },
    ];
    let out = Path::new(env!("CARGO_TARGET_TMPDIR")).join("escaped");
    std::fs::create_dir_all(&out).unwrap();
    let Some(left) = vb_kit::escaped_leaks("totp", &calls, &out) else { return };
    assert!(left.is_empty(), "secrets left in memory, {}:\n{}", left.len(), left.join("\n"));
}

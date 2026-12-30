//! No secret written with an escape is left in memory by the Blood library:
//! each kind of escape, short and long, with a planted copy to prove the scan
//! (vb_kit::escaped_leaks). macOS and Linux.
#![cfg(any(target_os = "macos", target_os = "linux"))]

use std::path::Path;
use vb_kit::EscapedCall;

#[test]
fn blood_leaves_no_escaped_secret_in_memory() {
    let calls = [
        EscapedCall { symbol: "vb_code_import_export", shape: "one", json: r#"{"header":{},"db":{"entries":[{"type":"totp","name":"bob","info":{"secret":"@","digits":6}}]}}"#, answers: true },
        EscapedCall { symbol: "vb_code_import_export", shape: "one", json: r#"{"services":[{"name":"Shop","secret":"@","otp":{"account":"bob"}}]}"#, answers: true },
        EscapedCall { symbol: "vb_code_import_export", shape: "one", json: r#"{"header":{},"x":"@","db":{"entries":[{"type":"totp","note":"@","name":"bob","info":{"secret":"MY"}}]}}"#, answers: true },
        EscapedCall { symbol: "vb_code_import_plan", shape: "plan", json: r#"[{"id":"a","host":"shop.com","username":"bob","password":"@","notes":"@","quick":false,"updated_at":20,"totp":{"secret":"@","issuer":"","account":"","digits":6,"period":30,"fixed":true}}]"#, answers: true },
    ];
    let out = Path::new(env!("CARGO_TARGET_TMPDIR")).join("escaped");
    std::fs::create_dir_all(&out).unwrap();
    let Some(left) = vb_kit::escaped_leaks("code_import", &calls, &out) else { return };
    assert!(left.is_empty(), "secrets left in memory, {}:\n{}", left.len(), left.join("\n"));
}

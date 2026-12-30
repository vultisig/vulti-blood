//! No secret written with an escape is left in memory by the Blood library:
//! each kind of escape, short and long, with a planted copy to prove the scan
//! (vb_kit::escaped_leaks). macOS and Linux.
#![cfg(any(target_os = "macos", target_os = "linux"))]

use std::path::Path;
use vb_kit::EscapedCall;

#[test]
fn blood_leaves_no_escaped_secret_in_memory() {
    let calls = [
        EscapedCall { symbol: "vb_merge_entry", shape: "one", json: r#"{"id":"a","host":"shop.com","username":"bob","password":"@","notes":"","quick":false,"updated_at":20}"#, answers: true },
        EscapedCall { symbol: "vb_merge_entry", shape: "one", json: r#"{"id":"a","host":"shop.com","username":"bob","password":"","notes":"@","quick":false,"updated_at":20}"#, answers: true },
        EscapedCall { symbol: "vb_merge_entry", shape: "one", json: r#"{"id":"a","host":"shop.com","username":"bob","password":"","notes":"","quick":false,"updated_at":20,"password_history":[{"password":"@","replaced_at":4}],"note_line":"@"}"#, answers: true },
        EscapedCall { symbol: "vb_merge_entry", shape: "one", json: r#"{"id":"a","host":"shop.com","username":"bob","password":"","notes":"","quick":false,"updated_at":20,"item":{"kind":"card","fields":{"number":"@"}}}"#, answers: true },
        EscapedCall { symbol: "vb_merge_entry", shape: "one", json: r#"{"id":"a","host":"shop.com","username":"bob","password":"","notes":"","quick":false,"updated_at":20,"totp":{"secret":"@","issuer":"","account":"","digits":6,"period":30,"fixed":true}}"#, answers: true },
        EscapedCall { symbol: "vb_merge_entry", shape: "one", json: r#"{"id":"a","host":"shop.com","username":"bob","password":"","notes":"","quick":false,"updated_at":20,"file":{"label":"l","name":"n","mime":"m","size":1,"blob":"b","key":"@"}}"#, answers: true },
        EscapedCall { symbol: "vb_merge_entry", shape: "one", json: r#"{"id":"a","host":"shop.com","username":"bob","password":"","notes":"","quick":false,"updated_at":20,"of_tomorrow":["@",{"a":"@"}]}"#, answers: true },
        EscapedCall { symbol: "vb_merge_compact", shape: "one", json: r#"{"id":"a","host":"shop.com","username":"bob","password":"@","notes":"@","quick":false,"updated_at":20}"#, answers: true },
        EscapedCall { symbol: "vb_merge_stamped", shape: "twice", json: r#"{"id":"a","host":"shop.com","username":"bob","password":"@","notes":"@","quick":false,"updated_at":20}"#, answers: true },
        EscapedCall { symbol: "vb_merge_versions", shape: "list", json: r#"{"id":"a","host":"shop.com","username":"bob","password":"@","notes":"@","quick":false,"updated_at":20}"#, answers: true },
    ];
    let out = Path::new(env!("CARGO_TARGET_TMPDIR")).join("escaped");
    std::fs::create_dir_all(&out).unwrap();
    let Some(left) = vb_kit::escaped_leaks("merge", &calls, &out) else { return };
    assert!(left.is_empty(), "secrets left in memory, {}:\n{}", left.len(), left.join("\n"));
}

//! No secret written with an escape is left in memory by the Blood library:
//! each kind of escape, short and long, with a planted copy to prove the scan
//! (vb_kit::escaped_leaks). macOS and Linux.
#![cfg(any(target_os = "macos", target_os = "linux"))]

use std::path::Path;
use vb_kit::EscapedCall;

#[test]
fn blood_leaves_no_escaped_secret_in_memory() {
    let calls = [
        EscapedCall { symbol: "vb_item_json", shape: "one", json: r#"{"kind":"card","fields":{"number":"@"}}"#, answers: true },
        EscapedCall { symbol: "vb_item_json", shape: "one", json: r#"{"kind":"note","title":"@","folder":"@"}"#, answers: true },
        EscapedCall { symbol: "vb_item_json", shape: "one", json: r#"{"kind":"note","of_tomorrow":["@"],"later":"\ud800"}"#, answers: true },
        EscapedCall { symbol: "vb_item_json", shape: "one", json: r#"["card","@",{"b":"@","a":"@","b":"@"}]"#, answers: true },
        EscapedCall { symbol: "vb_item_display_title", shape: "one", json: r#"{"kind":"ssh","fields":{"private_key":"@"}}"#, answers: true },
        EscapedCall { symbol: "vb_item_search_text", shape: "one", json: r#"{"kind":"wifi","fields":{"ssid":"Home","password":"@"}}"#, answers: true },
        EscapedCall { symbol: "vb_item_wifi_qr", shape: "one", json: r#"{"kind":"wifi","fields":{"ssid":"Home","password":"@"}}"#, answers: true },
    ];
    let out = Path::new(env!("CARGO_TARGET_TMPDIR")).join("escaped");
    std::fs::create_dir_all(&out).unwrap();
    let Some(left) = vb_kit::escaped_leaks("item", &calls, &out) else { return };
    assert!(left.is_empty(), "secrets left in memory, {}:\n{}", left.len(), left.join("\n"));
}

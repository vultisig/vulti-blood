//! The reader itself leaves nothing of a secret written with an escape
//! (vb_kit::escaped_leaks), nor of one in a document it refuses. macOS and Linux.
#![cfg(any(target_os = "macos", target_os = "linux"))]

use std::path::Path;
use vb_kit::EscapedCall;

#[test]
fn the_reader_leaves_no_escaped_secret_in_memory() {
    let call = |symbol, json, answers| EscapedCall { symbol, shape: "one", json, answers };
    let calls = [
        call("vb_sjson_value", r#"{"a":"@","b":["@",{"@":"@"}]}"#, true),
        call("vb_sjson_value", r#"{"a":"@","b":["@",{"@":"@"}]"#, false),
        call("vb_sjson_shape", r#"{"a":"@","c":["@"],"d":{"k":"@"},"e":{"a":"@"},"x":"@"}"#, true),
        call("vb_sjson_shape", r#"{"a":"@","c":["@"],"d":{"k":"@"},"e":{"a":"@","n":256}}"#, false),
    ];
    let out = Path::new(env!("CARGO_TARGET_TMPDIR")).join("escaped");
    std::fs::create_dir_all(&out).unwrap();
    let Some(left) = vb_kit::escaped_leaks("sjson", &calls, &out) else { return };
    assert!(left.is_empty(), "secrets left in memory, {}:\n{}", left.len(), left.join("\n"));
}

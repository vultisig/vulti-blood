//! What of `blob` is too short to time through the seam, looped inside a
//! library of its own. `crypto-seam/bench-small.sh blob <scratch folder>`.
use vulti_core::blob::{folder_path, is_blob_id};

/// The Blood loop is given its text once: Rust's need not check it each time.
fn str(b: &[u8]) -> &str {
    // SAFETY: all the inputs below are UTF-8.
    unsafe { std::str::from_utf8_unchecked(b) }
}

fn main() {
    let path = |b: &[u8]| folder_path(str(b)).len() as u64;
    let is_id = |b: &[u8]| is_blob_id(str(b)) as u64;
    vc_kit::small("blob", &[
        ("folder_path, one name", 1, b"Taxes".to_vec(), &path),
        ("folder_path, to clean", 1, b"  Taxes / /2025/".to_vec(), &path),
        ("folder_path, long", 1, "Documents of the house/2025/Insurance/Letters/".repeat(3).into(), &path),
        ("folder_path, not ASCII", 1, "Behörden/Übersicht/ \u{3000}2025 ".into(), &path),
        ("is_blob_id", 2, b"0123456789abcdef".repeat(4), &is_id),
    ]);
}

//! The harness of vulti-core's item.rs (PORTING.md, "The harness crate"):
//! the Rust reference, directly and behind the C seam (seam/item.h), the
//! Blood library behind the same seam, and the cases to compare them on.

pub mod blood;
pub mod gen;
pub mod reference;
pub mod seam_c;
pub mod tally;
pub mod vectors;

/// The seam's operations, by name, without the `vb_item_` prefix.
pub const OPS: [&str; 15] = [
    "kinds",
    "constants",
    "kind",
    "card_network",
    "json",
    "field",
    "photos",
    "with_photos",
    "id_name",
    "photo_label",
    "display_title",
    "auto_title",
    "search_text",
    "wifi_qr",
    "from_wifi_qr",
];

/// How many byte strings an operation takes.
pub fn arity(op: &str) -> usize {
    match op {
        "kinds" | "constants" => 0,
        "field" | "with_photos" => 2,
        _ => 1,
    }
}

/// The module's operations: bytes in, bytes out as seam/item.h lays them
/// out, `None` for no result.
pub trait ItemOps {
    fn run(&self, op: &str, args: &[&[u8]]) -> Option<Vec<u8>>;
}

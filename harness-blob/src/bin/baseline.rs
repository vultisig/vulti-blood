//! Timings: the Rust reference and the Blood library, both through the C
//! seam. `cargo run --release -p vb-blob --bin baseline`.
fn main() {
    vb_blob::MODULE.baseline(&vb_blob::timed());
}

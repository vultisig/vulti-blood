//! Timings: the Rust reference and the Blood library, both through the C
//! seam. `cargo run --release -p vb-share --bin baseline`.
fn main() {
    vb_share::MODULE.baseline(&vb_share::timed());
}

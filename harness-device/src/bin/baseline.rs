//! Timings: the Rust reference and the Blood library, both through the C
//! seam. `cargo run --release -p vb-device --bin baseline`.
fn main() {
    vb_device::MODULE.baseline(&vb_device::timed());
}

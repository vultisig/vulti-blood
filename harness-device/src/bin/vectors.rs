//! Writes vectors/device.tsv, the reference's answers: the same file on every run.
fn main() {
    vb_device::MODULE.write_vectors();
}

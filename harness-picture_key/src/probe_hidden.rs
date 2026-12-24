//! Compiled as a child of the reference's hidden/mod.rs (build.rs), so
//! that it sees what is private there. Not Vulti's.

use super::*;

pub use super::read::probe as reading;
pub use super::CODED;

pub fn message_bits(key: &[u8; KEY]) -> Vec<u8> {
    super::message_bits(key).to_vec()
}

pub fn coded_of(key: &[u8; KEY], scramble: usize) -> Vec<u8> {
    super::coded_of(key, scramble).to_vec()
}

pub fn key_of(bits: &[u8]) -> Option<[u8; KEY]> {
    super::key_of(bits).map(|k| *k)
}

pub fn to_side(rgba: &[u8], w: usize, h: usize) -> (Vec<u8>, usize, usize) {
    super::to_side(rgba, w, h)
}

/// Signs, bits, pilots.
pub fn layout(n: usize) -> (Vec<f32>, Vec<u16>, Vec<f32>) {
    let l = Layout::new(n);
    (l.sign, l.bit, l.pilot)
}

pub fn tile(n: usize, coded: &[u8], pilot: f32) -> Vec<f32> {
    Layout::new(n).tile(coded, pilot).to_vec()
}

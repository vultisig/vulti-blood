//! Stand-in, NOT SHA-256: every use panics, so no result can rest on it.
pub struct Sha256;
pub trait Digest {
    fn new() -> Self;
    fn update(&mut self, data: impl AsRef<[u8]>);
    fn chain_update(self, data: impl AsRef<[u8]>) -> Self;
    fn finalize(self) -> [u8; 32];
    fn digest(data: impl AsRef<[u8]>) -> [u8; 32];
}
impl Digest for Sha256 {
    fn new() -> Self { panic!("stand-in") }
    fn update(&mut self, _: impl AsRef<[u8]>) { panic!("stand-in") }
    fn chain_update(self, _: impl AsRef<[u8]>) -> Self { panic!("stand-in") }
    fn finalize(self) -> [u8; 32] { panic!("stand-in") }
    fn digest(_: impl AsRef<[u8]>) -> [u8; 32] { panic!("stand-in") }
}

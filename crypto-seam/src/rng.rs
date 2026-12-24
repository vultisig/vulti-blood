//! Where the seam's random bytes come from: the system, and nothing else. In
//! test mode (a cargo feature, never in a build that ships) a thread can ask
//! for a stream of its own instead.

use core::convert::Infallible;
use rand_core::{TryCryptoRng, TryRng};

/// What a panic carries when the system gives no random bytes: `CryptoRng`
/// has no other way to say so.
pub struct NoRandom;

/// The seam's generator, as `vulti_core::rng::OsRng` reads it.
#[derive(Clone, Copy, Default)]
pub struct SeamRng;

impl TryRng for SeamRng {
    type Error = Infallible;
    fn try_next_u32(&mut self) -> Result<u32, Infallible> {
        let mut b = [0u8; 4];
        self.try_fill_bytes(&mut b)?;
        Ok(u32::from_le_bytes(b))
    }
    fn try_next_u64(&mut self) -> Result<u64, Infallible> {
        let mut b = [0u8; 8];
        self.try_fill_bytes(&mut b)?;
        Ok(u64::from_le_bytes(b))
    }
    fn try_fill_bytes(&mut self, dst: &mut [u8]) -> Result<(), Infallible> {
        #[cfg(feature = "test-mode")]
        if crate::test_mode::fill(dst) {
            return Ok(());
        }
        if getrandom::fill(dst).is_err() {
            std::panic::panic_any(NoRandom);
        }
        Ok(())
    }
}

impl TryCryptoRng for SeamRng {}

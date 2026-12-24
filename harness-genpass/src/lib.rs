//! The parity harness of `genpass` (seam/genpass.h): the Rust reference,
//! called directly ([`RustRef`]) and through its C exports ([`CSeam`]),
//! and the Blood library ([`BloodSeam`]).

pub mod gen;
pub mod seam_c;
pub mod vectors;

pub use seam_c::{BloodSeam, CSeam};

use core::convert::Infallible;
use rand_core::{TryCryptoRng, TryRng};
use vulti_core::genpass::{self, PasswordStyle};

/// One call of a seam function.
#[derive(Clone, Debug, PartialEq, Eq)]
pub enum Case {
    Generate { style: Style, random: Vec<u8> },
    Bits(Style),
    CrackTimes(Style),
    /// The f64's bits.
    Duration(u64),
    Strength(Style),
}

/// The three scalars as they cross the seam.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Style {
    pub words: u64,
    pub digits: u64,
    pub special: u64,
}

impl Style {
    pub fn get(self) -> Option<PasswordStyle> {
        let flag = |v| match v {
            0 => Some(false),
            1 => Some(true),
            _ => None,
        };
        Some(PasswordStyle {
            words: u8::try_from(self.words).ok()?,
            digits: flag(self.digits)?,
            special: flag(self.special)?,
        })
    }
}

impl Case {
    pub fn op(&self) -> &'static str {
        match self {
            Case::Generate { .. } => "generate_password",
            Case::Bits(_) => "password_bits",
            Case::CrackTimes(_) => "crack_times",
            Case::Duration(_) => "human_duration",
            Case::Strength(_) => "strength_line",
        }
    }
}

pub trait Genpass {
    /// The result's bytes, `None` for `VB_NONE` (or a trap).
    fn run(&self, c: &Case) -> Option<Vec<u8>>;
}

/// `OsRng`'s reads (rng.rs: little-endian words over `fill_bytes`) from
/// supplied bytes. `CryptoRng` is infallible, so running out cannot be an
/// error here: it is remembered, zeros are handed out (which every draw
/// accepts, so the call ends), and [`RustRef`] throws the result away.
pub struct Supplied<'a> {
    src: &'a [u8],
    pub used: usize,
    pub ran_out: bool,
}

impl<'a> Supplied<'a> {
    pub fn new(src: &'a [u8]) -> Self {
        Supplied { src, used: 0, ran_out: false }
    }
}

impl TryRng for Supplied<'_> {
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
        match self.src.get(self.used..self.used + dst.len()) {
            Some(b) if !self.ran_out => {
                dst.copy_from_slice(b);
                self.used += dst.len();
            }
            _ => {
                self.ran_out = true;
                dst.fill(0);
            }
        }
        Ok(())
    }
}

// For the test's sake: `generate_password` asks for the marker.
impl TryCryptoRng for Supplied<'_> {}

/// Vulti's own code at the pin.
pub struct RustRef;

impl Genpass for RustRef {
    fn run(&self, c: &Case) -> Option<Vec<u8>> {
        match c {
            Case::Generate { style, random } => {
                let mut rng = Supplied::new(random);
                let p = genpass::generate_password(style.get()?, &mut rng).ok()?;
                if rng.ran_out {
                    return None;
                }
                let mut out = (rng.used as u32).to_le_bytes().to_vec();
                out.extend_from_slice(p.as_bytes());
                Some(out)
            }
            Case::Bits(s) => Some(genpass::password_bits(s.get()?).to_le_bytes().to_vec()),
            Case::CrackTimes(s) => {
                let t = genpass::crack_times(s.get()?);
                let mut out = t.careless_secs.to_bits().to_le_bytes().to_vec();
                out.extend_from_slice(&t.proper_secs.to_bits().to_le_bytes());
                Some(out)
            }
            Case::Duration(bits) => Some(genpass::human_duration(f64::from_bits(*bits)).into_bytes()),
            Case::Strength(s) => Some(genpass::strength_line(s.get()?).into_bytes()),
        }
    }
}

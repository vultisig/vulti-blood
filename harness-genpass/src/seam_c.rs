//! The C symbols of seam/genpass.h over the Rust reference, and callers
//! of those symbols: here ([`CSeam`]) and in the Blood library
//! ([`BloodSeam`]).

use crate::{Case, Genpass, RustRef, Style};
use vb_kit::{call_out, slice, write_out, Lib, Trap, VB_NONE, VB_TOO_SMALL};
use vulti_core::genpass::{generate_password, MAX_WORDS, MIN_WORDS};
use vulti_core::rng::OsRng;
use zeroize::Zeroizing;

/// `VB_GENPASS_LONGEST`.
pub const LONGEST: usize = 84;

/// # Safety
/// As seam/genpass.h: valid pointers for their lengths, `out` apart.
#[no_mangle]
pub unsafe extern "C" fn vb_genpass_generate_password(
    words: u64, digits: u64, special: u64, random: *const u8, random_len: usize, out: *mut u8, out_cap: usize,
) -> i32 {
    let Some(random) = slice(random, random_len) else { return VB_NONE };
    let c = Case::Generate { style: Style { words, digits, special }, random: random.to_vec() };
    write_out(RustRef.run(&c).as_deref(), out, out_cap)
}

/// # Safety
/// As seam/genpass.h.
#[no_mangle]
pub unsafe extern "C" fn vb_genpass_generate_password_system(words: u64, digits: u64, special: u64, out: *mut u8, out_cap: usize) -> i32 {
    let Some(style) = (Style { words, digits, special }).get() else { return VB_NONE };
    if !(MIN_WORDS..=MAX_WORDS).contains(&style.words) {
        return VB_NONE;
    }
    if out_cap < LONGEST {
        return VB_TOO_SMALL;
    }
    let p = generate_password(style, &mut OsRng).ok().map(Zeroizing::new);
    write_out(p.as_ref().map(|p| p.as_bytes()), out, out_cap)
}

/// # Safety
/// As seam/genpass.h.
#[no_mangle]
pub unsafe extern "C" fn vb_genpass_password_bits(words: u64, digits: u64, special: u64, out: *mut u8, out_cap: usize) -> i32 {
    write_out(RustRef.run(&Case::Bits(Style { words, digits, special })).as_deref(), out, out_cap)
}

/// # Safety
/// As seam/genpass.h.
#[no_mangle]
pub unsafe extern "C" fn vb_genpass_crack_times(words: u64, digits: u64, special: u64, out: *mut u8, out_cap: usize) -> i32 {
    write_out(RustRef.run(&Case::CrackTimes(Style { words, digits, special })).as_deref(), out, out_cap)
}

/// # Safety
/// As seam/genpass.h.
#[no_mangle]
pub unsafe extern "C" fn vb_genpass_human_duration(secs_bits: u64, out: *mut u8, out_cap: usize) -> i32 {
    write_out(RustRef.run(&Case::Duration(secs_bits)).as_deref(), out, out_cap)
}

/// # Safety
/// As seam/genpass.h.
#[no_mangle]
pub unsafe extern "C" fn vb_genpass_strength_line(words: u64, digits: u64, special: u64, out: *mut u8, out_cap: usize) -> i32 {
    write_out(RustRef.run(&Case::Strength(Style { words, digits, special })).as_deref(), out, out_cap)
}

type GenerateFn = unsafe extern "C" fn(u64, u64, u64, *const u8, usize, *mut u8, usize) -> i32;
type StyleFn = unsafe extern "C" fn(u64, u64, u64, *mut u8, usize) -> i32;
type DurationFn = unsafe extern "C" fn(u64, *mut u8, usize) -> i32;

/// The five functions of one library.
#[derive(Clone, Copy)]
pub struct Fns {
    generate: GenerateFn,
    pub system: StyleFn,
    bits: StyleFn,
    crack_times: StyleFn,
    duration: DurationFn,
    strength: StyleFn,
}

impl Fns {
    pub const RUST: Fns = Fns {
        generate: vb_genpass_generate_password,
        system: vb_genpass_generate_password_system,
        bits: vb_genpass_password_bits,
        crack_times: vb_genpass_crack_times,
        duration: vb_genpass_human_duration,
        strength: vb_genpass_strength_line,
    };

    /// One raw call into `out`.
    ///
    /// # Safety
    /// `out` must be valid for `cap` bytes.
    pub unsafe fn call(&self, c: &Case, out: *mut u8, cap: usize) -> i32 {
        let style = |f: StyleFn, s: &Style| f(s.words, s.digits, s.special, out, cap);
        match c {
            Case::Generate { style: s, random } => {
                (self.generate)(s.words, s.digits, s.special, random.as_ptr(), random.len(), out, cap)
            }
            Case::Bits(s) => style(self.bits, s),
            Case::CrackTimes(s) => style(self.crack_times, s),
            Case::Duration(b) => (self.duration)(*b, out, cap),
            Case::Strength(s) => style(self.strength, s),
        }
    }
}

/// The reference through its C symbols.
pub struct CSeam;

impl Genpass for CSeam {
    fn run(&self, c: &Case) -> Option<Vec<u8>> {
        call_out(|out, cap| unsafe { Fns::RUST.call(c, out, cap) }).into_bytes()
    }
}

/// The Blood library through the same symbols.
pub struct BloodSeam {
    pub lib: Lib,
    pub fns: Fns,
}

impl BloodSeam {
    /// `None` (with a note) when the library is not built; a panic then
    /// under `VB_REQUIRE_BLOOD=1`, and always for one that does not load.
    pub fn load_or_skip() -> Option<BloodSeam> {
        let lib = Lib::load_or_skip("genpass")?;
        assert!(lib.reports_traps(), "no blood_last_trap_code");
        // The library's own symbols, not this crate's exports.
        assert_ne!(lib.addr("vb_genpass_generate_password"), Some(vb_genpass_generate_password as *const () as usize));
        let fns = unsafe {
            Fns {
                generate: lib.sym("vb_genpass_generate_password").unwrap(),
                system: lib.sym("vb_genpass_generate_password_system").unwrap(),
                bits: lib.sym("vb_genpass_password_bits").unwrap(),
                crack_times: lib.sym("vb_genpass_crack_times").unwrap(),
                duration: lib.sym("vb_genpass_human_duration").unwrap(),
                strength: lib.sym("vb_genpass_strength_line").unwrap(),
            }
        };
        Some(BloodSeam { lib, fns })
    }

    pub fn take_trap(&self) -> Option<Trap> {
        self.lib.take_trap()
    }
}

impl Genpass for BloodSeam {
    fn run(&self, c: &Case) -> Option<Vec<u8>> {
        self.lib.call(|out, cap| unsafe { self.fns.call(c, out, cap) }).into_bytes()
    }
}

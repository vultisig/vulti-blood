//! One call of the seam as data ([`Case`]), and the three ways to run it:
//! the reference called directly, the reference through its C symbols, and
//! the Blood library through the same symbols.

use crate::{ops, seam_c};
use vb_kit::{call_out, Lib, Out};

/// The operations, in the header's order. A case's `op` indexes it.
pub const OPS: [&str; 16] = [
    "rng",
    "from_rgba",
    "to_rgba",
    "sample",
    "blur",
    "resize",
    "noise",
    "fbm",
    "crop",
    "whiten",
    "fft2",
    "fft2_part",
    "xcorr",
    "conv_encode",
    "conv_decode",
    "par_map",
];

/// The arguments of an operation in order: `S` a slice, `N` a u64.
pub const ARGS: [&str; 16] = [
    "NNNNNN",
    "SNN",
    "S",
    "SS",
    "SN",
    "SNN",
    "NNNN",
    "NNNNN",
    "SNNNN",
    "SNN",
    "SN",
    "SNSS",
    "SSN",
    "S",
    "S",
    "S",
];

/// One call: its slices and its numbers, each in order.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Case {
    pub op: usize,
    pub slices: Vec<Vec<u8>>,
    pub nums: Vec<u64>,
}

impl Case {
    pub fn new(op: &str, slices: Vec<Vec<u8>>, nums: Vec<u64>) -> Case {
        let op = OPS.iter().position(|o| *o == op).expect("an operation");
        let count = |c| ARGS[op].chars().filter(|x| *x == c).count();
        assert_eq!((slices.len(), nums.len()), (count('S'), count('N')), "{}", OPS[op]);
        Case { op, slices, nums }
    }

    pub fn name(&self) -> &'static str {
        OPS[self.op]
    }
}

pub trait Seam {
    fn run(&self, c: &Case) -> Out;
}

/// The reference, called directly.
pub struct Direct;

impl Seam for Direct {
    fn run(&self, c: &Case) -> Out {
        let (s, n) = (&c.slices, &c.nums);
        call_out(|p, cap| {
            let out = unsafe { std::slice::from_raw_parts_mut(p, cap) };
            match c.op {
                0 => ops::rng(n[0], n[1], n[2], n[3], n[4], n[5], out),
                1 => ops::from_rgba(&s[0], n[0], n[1], out),
                2 => ops::to_rgba(&s[0], out),
                3 => ops::sample(&s[0], &s[1], out),
                4 => ops::blur(&s[0], n[0], out),
                5 => ops::resize(&s[0], n[0], n[1], out),
                6 => ops::noise(n[0], n[1], n[2], n[3], out),
                7 => ops::fbm(n[0], n[1], n[2], n[3], n[4], out),
                8 => ops::crop(&s[0], n[0], n[1], n[2], n[3], out),
                9 => ops::whiten(&s[0], n[0], n[1], out),
                10 => ops::fft2(&s[0], n[0], out),
                11 => ops::fft2_part(&s[0], n[0], &s[1], &s[2], out),
                12 => ops::xcorr(&s[0], &s[1], n[0], out),
                13 => ops::conv_encode(&s[0], out),
                14 => ops::conv_decode(&s[0], out),
                15 => ops::par_map(&s[0], out),
                _ => unreachable!(),
            }
        })
    }
}

/// The C functions of one library.
pub struct Fns {
    rng: unsafe extern "C" fn(u64, u64, u64, u64, u64, u64, *mut u8, usize) -> i32,
    from_rgba: unsafe extern "C" fn(*const u8, usize, u64, u64, *mut u8, usize) -> i32,
    to_rgba: unsafe extern "C" fn(*const u8, usize, *mut u8, usize) -> i32,
    sample: unsafe extern "C" fn(*const u8, usize, *const u8, usize, *mut u8, usize) -> i32,
    blur: unsafe extern "C" fn(*const u8, usize, u64, *mut u8, usize) -> i32,
    resize: unsafe extern "C" fn(*const u8, usize, u64, u64, *mut u8, usize) -> i32,
    noise: unsafe extern "C" fn(u64, u64, u64, u64, *mut u8, usize) -> i32,
    fbm: unsafe extern "C" fn(u64, u64, u64, u64, u64, *mut u8, usize) -> i32,
    crop: unsafe extern "C" fn(*const u8, usize, u64, u64, u64, u64, *mut u8, usize) -> i32,
    whiten: unsafe extern "C" fn(*const u8, usize, u64, u64, *mut u8, usize) -> i32,
    fft2: unsafe extern "C" fn(*const u8, usize, u64, *mut u8, usize) -> i32,
    fft2_part: unsafe extern "C" fn(*const u8, usize, u64, *const u8, usize, *const u8, usize, *mut u8, usize) -> i32,
    xcorr: unsafe extern "C" fn(*const u8, usize, *const u8, usize, u64, *mut u8, usize) -> i32,
    conv_encode: unsafe extern "C" fn(*const u8, usize, *mut u8, usize) -> i32,
    conv_decode: unsafe extern "C" fn(*const u8, usize, *mut u8, usize) -> i32,
    par_map: unsafe extern "C" fn(*const u8, usize, *mut u8, usize) -> i32,
}

impl Fns {
    /// This crate's own exports.
    pub fn reference() -> Fns {
        Fns {
            rng: seam_c::vb_picture_rng,
            from_rgba: seam_c::vb_picture_from_rgba,
            to_rgba: seam_c::vb_picture_to_rgba,
            sample: seam_c::vb_picture_sample,
            blur: seam_c::vb_picture_blur,
            resize: seam_c::vb_picture_resize,
            noise: seam_c::vb_picture_noise,
            fbm: seam_c::vb_picture_fbm,
            crop: seam_c::vb_picture_crop,
            whiten: seam_c::vb_picture_whiten,
            fft2: seam_c::vb_picture_fft2,
            fft2_part: seam_c::vb_picture_fft2_part,
            xcorr: seam_c::vb_picture_xcorr,
            conv_encode: seam_c::vb_picture_conv_encode,
            conv_decode: seam_c::vb_picture_conv_decode,
            par_map: seam_c::vb_picture_par_map,
        }
    }

    fn of(lib: &Lib) -> Result<Fns, String> {
        unsafe {
            Ok(Fns {
                rng: lib.sym("vb_picture_rng")?,
                from_rgba: lib.sym("vb_picture_from_rgba")?,
                to_rgba: lib.sym("vb_picture_to_rgba")?,
                sample: lib.sym("vb_picture_sample")?,
                blur: lib.sym("vb_picture_blur")?,
                resize: lib.sym("vb_picture_resize")?,
                noise: lib.sym("vb_picture_noise")?,
                fbm: lib.sym("vb_picture_fbm")?,
                crop: lib.sym("vb_picture_crop")?,
                whiten: lib.sym("vb_picture_whiten")?,
                fft2: lib.sym("vb_picture_fft2")?,
                fft2_part: lib.sym("vb_picture_fft2_part")?,
                xcorr: lib.sym("vb_picture_xcorr")?,
                conv_encode: lib.sym("vb_picture_conv_encode")?,
                conv_decode: lib.sym("vb_picture_conv_decode")?,
                par_map: lib.sym("vb_picture_par_map")?,
            })
        }
    }

    /// # Safety
    /// `out` must be valid for `cap` bytes of writing.
    pub unsafe fn call(&self, c: &Case, out: *mut u8, cap: usize) -> i32 {
        let (s, n) = (&c.slices, &c.nums);
        match c.op {
            0 => (self.rng)(n[0], n[1], n[2], n[3], n[4], n[5], out, cap),
            1 => (self.from_rgba)(s[0].as_ptr(), s[0].len(), n[0], n[1], out, cap),
            2 => (self.to_rgba)(s[0].as_ptr(), s[0].len(), out, cap),
            3 => (self.sample)(s[0].as_ptr(), s[0].len(), s[1].as_ptr(), s[1].len(), out, cap),
            4 => (self.blur)(s[0].as_ptr(), s[0].len(), n[0], out, cap),
            5 => (self.resize)(s[0].as_ptr(), s[0].len(), n[0], n[1], out, cap),
            6 => (self.noise)(n[0], n[1], n[2], n[3], out, cap),
            7 => (self.fbm)(n[0], n[1], n[2], n[3], n[4], out, cap),
            8 => (self.crop)(s[0].as_ptr(), s[0].len(), n[0], n[1], n[2], n[3], out, cap),
            9 => (self.whiten)(s[0].as_ptr(), s[0].len(), n[0], n[1], out, cap),
            10 => (self.fft2)(s[0].as_ptr(), s[0].len(), n[0], out, cap),
            11 => (self.fft2_part)(s[0].as_ptr(), s[0].len(), n[0], s[1].as_ptr(), s[1].len(), s[2].as_ptr(), s[2].len(), out, cap),
            12 => (self.xcorr)(s[0].as_ptr(), s[0].len(), s[1].as_ptr(), s[1].len(), n[0], out, cap),
            13 => (self.conv_encode)(s[0].as_ptr(), s[0].len(), out, cap),
            14 => (self.conv_decode)(s[0].as_ptr(), s[0].len(), out, cap),
            15 => (self.par_map)(s[0].as_ptr(), s[0].len(), out, cap),
            _ => unreachable!(),
        }
    }
}

/// The reference through its C symbols.
pub struct RustC(pub Fns);

impl Seam for RustC {
    fn run(&self, c: &Case) -> Out {
        call_out(|p, cap| unsafe { self.0.call(c, p, cap) })
    }
}

/// The Blood library.
pub struct Blood {
    pub lib: Lib,
    pub fns: Fns,
}

impl Blood {
    /// `None` when it is not built ([`Lib::load_or_skip`]).
    pub fn load_or_skip() -> Option<Blood> {
        let lib = Lib::load_or_skip("picture")?;
        assert_ne!(
            lib.addr("vb_picture_rng"),
            Some(seam_c::vb_picture_rng as *const () as usize),
            "the library's symbol resolved to the reference's"
        );
        let fns = Fns::of(&lib).unwrap_or_else(|e| panic!("{e}"));
        Some(Blood { lib, fns })
    }
}

impl Seam for Blood {
    fn run(&self, c: &Case) -> Out {
        self.lib.call(|p, cap| unsafe { self.fns.call(c, p, cap) })
    }
}

//! One call of the seam as data ([`Case`]), and the three ways to run it:
//! the reference called directly, the reference through its C symbols, and
//! the Blood library through the same symbols.

use crate::{ops, seam_c};
use vb_kit::{call_out, Lib, Out};

/// The operations, in the header's order. A case's `op` indexes it.
pub const OPS: [&str; 16] = [
    "info",
    "style_of",
    "variant_of",
    "name_of",
    "style_name",
    "gallery",
    "render",
    "jpeg",
    "noise",
    "quantize",
    "shrink",
    "screenshot",
    "print_photo",
    "suite_name",
    "suite",
    "math",
];

/// The arguments of an operation in order: `S` a slice, `N` a u64.
pub const ARGS: [&str; 16] = [
    "",
    "N",
    "N",
    "N",
    "N",
    "NNN",
    "NNNNN",
    "SN",
    "SNN",
    "S",
    "SN",
    "S",
    "SNNNNN",
    "N",
    "SN",
    "SSN",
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
                0 => ops::info(out),
                1 => ops::style_of(n[0], out),
                2 => ops::variant_of(n[0], out),
                3 => ops::name_of(n[0], out),
                4 => ops::style_name(n[0], out),
                5 => ops::gallery(n[0], n[1], n[2], out),
                6 => ops::render(n[0], n[1], n[2], n[3], n[4], out),
                7 => ops::jpeg(&s[0], n[0], out),
                8 => ops::noise(&s[0], n[0], n[1], out),
                9 => ops::quantize(&s[0], out),
                10 => ops::shrink(&s[0], n[0], out),
                11 => ops::screenshot(&s[0], out),
                12 => ops::print_photo(&s[0], n[0], n[1], n[2], n[3], n[4], out),
                13 => ops::suite_name(n[0], out),
                14 => ops::suite(&s[0], n[0], out),
                15 => ops::math(&s[0], &s[1], n[0], out),
                _ => unreachable!(),
            }
        })
    }
}

/// The C functions of one library.
pub struct Fns {
    info: unsafe extern "C" fn(*mut u8, usize) -> i32,
    style_of: unsafe extern "C" fn(u64, *mut u8, usize) -> i32,
    variant_of: unsafe extern "C" fn(u64, *mut u8, usize) -> i32,
    name_of: unsafe extern "C" fn(u64, *mut u8, usize) -> i32,
    style_name: unsafe extern "C" fn(u64, *mut u8, usize) -> i32,
    gallery: unsafe extern "C" fn(u64, u64, u64, *mut u8, usize) -> i32,
    render: unsafe extern "C" fn(u64, u64, u64, u64, u64, *mut u8, usize) -> i32,
    jpeg: unsafe extern "C" fn(*const u8, usize, u64, *mut u8, usize) -> i32,
    noise: unsafe extern "C" fn(*const u8, usize, u64, u64, *mut u8, usize) -> i32,
    quantize: unsafe extern "C" fn(*const u8, usize, *mut u8, usize) -> i32,
    shrink: unsafe extern "C" fn(*const u8, usize, u64, *mut u8, usize) -> i32,
    screenshot: unsafe extern "C" fn(*const u8, usize, *mut u8, usize) -> i32,
    print_photo: unsafe extern "C" fn(*const u8, usize, u64, u64, u64, u64, u64, *mut u8, usize) -> i32,
    suite_name: unsafe extern "C" fn(u64, *mut u8, usize) -> i32,
    suite: unsafe extern "C" fn(*const u8, usize, u64, *mut u8, usize) -> i32,
    math: unsafe extern "C" fn(*const u8, usize, *const u8, usize, u64, *mut u8, usize) -> i32,
}

impl Fns {
    /// This crate's own exports.
    pub fn reference() -> Fns {
        Fns {
            info: seam_c::vb_picture_gallery_info,
            style_of: seam_c::vb_picture_gallery_style_of,
            variant_of: seam_c::vb_picture_gallery_variant_of,
            name_of: seam_c::vb_picture_gallery_name_of,
            style_name: seam_c::vb_picture_gallery_style_name,
            gallery: seam_c::vb_picture_gallery_gallery,
            render: seam_c::vb_picture_gallery_render,
            jpeg: seam_c::vb_picture_gallery_jpeg,
            noise: seam_c::vb_picture_gallery_noise,
            quantize: seam_c::vb_picture_gallery_quantize,
            shrink: seam_c::vb_picture_gallery_shrink,
            screenshot: seam_c::vb_picture_gallery_screenshot,
            print_photo: seam_c::vb_picture_gallery_print_photo,
            suite_name: seam_c::vb_picture_gallery_suite_name,
            suite: seam_c::vb_picture_gallery_suite,
            math: seam_c::vb_picture_gallery_math,
        }
    }

    fn of(lib: &Lib) -> Result<Fns, String> {
        unsafe {
            Ok(Fns {
                info: lib.sym("vb_picture_gallery_info")?,
                style_of: lib.sym("vb_picture_gallery_style_of")?,
                variant_of: lib.sym("vb_picture_gallery_variant_of")?,
                name_of: lib.sym("vb_picture_gallery_name_of")?,
                style_name: lib.sym("vb_picture_gallery_style_name")?,
                gallery: lib.sym("vb_picture_gallery_gallery")?,
                render: lib.sym("vb_picture_gallery_render")?,
                jpeg: lib.sym("vb_picture_gallery_jpeg")?,
                noise: lib.sym("vb_picture_gallery_noise")?,
                quantize: lib.sym("vb_picture_gallery_quantize")?,
                shrink: lib.sym("vb_picture_gallery_shrink")?,
                screenshot: lib.sym("vb_picture_gallery_screenshot")?,
                print_photo: lib.sym("vb_picture_gallery_print_photo")?,
                suite_name: lib.sym("vb_picture_gallery_suite_name")?,
                suite: lib.sym("vb_picture_gallery_suite")?,
                math: lib.sym("vb_picture_gallery_math")?,
            })
        }
    }

    /// # Safety
    /// `out` must be valid for `cap` bytes of writing.
    pub unsafe fn call(&self, c: &Case, out: *mut u8, cap: usize) -> i32 {
        let (s, n) = (&c.slices, &c.nums);
        match c.op {
            0 => (self.info)(out, cap),
            1 => (self.style_of)(n[0], out, cap),
            2 => (self.variant_of)(n[0], out, cap),
            3 => (self.name_of)(n[0], out, cap),
            4 => (self.style_name)(n[0], out, cap),
            5 => (self.gallery)(n[0], n[1], n[2], out, cap),
            6 => (self.render)(n[0], n[1], n[2], n[3], n[4], out, cap),
            7 => (self.jpeg)(s[0].as_ptr(), s[0].len(), n[0], out, cap),
            8 => (self.noise)(s[0].as_ptr(), s[0].len(), n[0], n[1], out, cap),
            9 => (self.quantize)(s[0].as_ptr(), s[0].len(), out, cap),
            10 => (self.shrink)(s[0].as_ptr(), s[0].len(), n[0], out, cap),
            11 => (self.screenshot)(s[0].as_ptr(), s[0].len(), out, cap),
            12 => (self.print_photo)(s[0].as_ptr(), s[0].len(), n[0], n[1], n[2], n[3], n[4], out, cap),
            13 => (self.suite_name)(n[0], out, cap),
            14 => (self.suite)(s[0].as_ptr(), s[0].len(), n[0], out, cap),
            15 => (self.math)(s[0].as_ptr(), s[0].len(), s[1].as_ptr(), s[1].len(), n[0], out, cap),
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
    /// `None` when it is not built and skipping is allowed
    /// ([`crate::may_skip`]); otherwise that fails the test.
    pub fn load_or_skip() -> Option<Blood> {
        let Some(lib) = Lib::load_or_skip("picture_gallery") else {
            crate::may_skip("the Blood library is not built");
            return None;
        };
        assert_ne!(
            lib.addr("vb_picture_gallery_info"),
            Some(seam_c::vb_picture_gallery_info as *const () as usize),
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

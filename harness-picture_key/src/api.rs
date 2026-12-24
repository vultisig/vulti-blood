//! One call of the seam as data ([`Case`]), and the three ways to run it:
//! the reference called directly, the reference through its C symbols, and
//! the Blood library through the same symbols.

use crate::{ops, seam_c};
use vb_kit::{call_out, Lib, Out};

/// The operations, in the header's order (almost), and their arguments in
/// order: `S` a slice, `N` a u64. A case's `op` indexes it.
pub const OPS: [(&str, &str); 24] = [
    ("embed", "SNNSSSN"),
    ("read", "SNNS"),
    ("read_gray", "SS"),
    ("find", "SNN"),
    ("to_side", "SNN"),
    ("format", "SN"),
    ("key_of", "S"),
    ("layout", "N"),
    ("tile", "SNS"),
    ("constants", ""),
    ("autocorr", "SN"),
    ("lattices", "SN"),
    ("orient", "SNS"),
    ("grow", "SNSNN"),
    ("soft", "SNSNNN"),
    ("decode", "SNSNNN"),
    ("fold", "SNSSSS"),
    ("locate", "SSNN"),
    ("equalize", "SSN"),
    ("homog", "SNS"),
    ("range", "SNNN"),
    ("math", "NS"),
    ("hide", "SNNS"),
    ("embed_checked", "SNNSSN"),
];

/// One call: its slices and its numbers, each in order. No `Debug`: a
/// slice may be a key.
#[derive(Clone, PartialEq, Eq)]
pub struct Case {
    pub op: usize,
    pub slices: Vec<Vec<u8>>,
    pub nums: Vec<u64>,
}

impl Case {
    pub fn new(op: &str, slices: Vec<Vec<u8>>, nums: Vec<u64>) -> Case {
        let op = OPS.iter().position(|o| o.0 == op).expect("an operation");
        let count = |c| OPS[op].1.chars().filter(|x| *x == c).count();
        assert_eq!((slices.len(), nums.len()), (count('S'), count('N')), "{}", OPS[op].0);
        Case { op, slices, nums }
    }

    pub fn name(&self) -> &'static str {
        OPS[self.op].0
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
                0 => ops::embed(&s[0], n[0], n[1], &s[1], &s[2], &s[3], n[2], out),
                1 => ops::read(&s[0], n[0], n[1], &s[1], out),
                2 => ops::read_gray(&s[0], &s[1], out),
                3 => ops::find(&s[0], n[0], n[1], out),
                4 => ops::to_side(&s[0], n[0], n[1], out),
                5 => ops::format(&s[0], n[0], out),
                6 => ops::key_of(&s[0], out),
                7 => ops::layout(n[0], out),
                8 => ops::tile(&s[0], n[0], &s[1], out),
                9 => ops::constants(out),
                10 => ops::autocorr(&s[0], n[0], out),
                11 => ops::lattices(&s[0], n[0], out),
                12 => ops::orient(&s[0], n[0], &s[1], out),
                13 => ops::grow(&s[0], n[0], &s[1], n[1], n[2], out),
                14 => ops::soft(&s[0], n[0], &s[1], n[1], n[2], n[3], out),
                15 => ops::decode(&s[0], n[0], &s[1], n[1], n[2], n[3], out),
                16 => ops::fold(&s[0], n[0], &s[1], &s[2], &s[3], &s[4], out),
                17 => ops::locate(&s[0], &s[1], n[0], n[1], out),
                18 => ops::equalize(&s[0], &s[1], n[0], out),
                19 => ops::homog(&s[0], n[0], &s[1], out),
                20 => ops::range(&s[0], n[0], n[1], n[2], out),
                21 => ops::math(n[0], &s[0], out),
                22 => ops::hide(&s[0], n[0], n[1], &s[1], out),
                23 => ops::embed_checked(&s[0], n[0], n[1], &s[1], &s[2], n[2], out),
                _ => unreachable!(),
            }
        })
    }
}

type P = *const u8;
type W = *mut u8;

/// The C functions of one library.
pub struct Fns {
    embed: unsafe extern "C" fn(P, usize, u64, u64, P, usize, P, usize, P, usize, u64, W, usize) -> i32,
    read: unsafe extern "C" fn(P, usize, u64, u64, P, usize, W, usize) -> i32,
    read_gray: unsafe extern "C" fn(P, usize, P, usize, W, usize) -> i32,
    find: unsafe extern "C" fn(P, usize, u64, u64, W, usize) -> i32,
    to_side: unsafe extern "C" fn(P, usize, u64, u64, W, usize) -> i32,
    format: unsafe extern "C" fn(P, usize, u64, W, usize) -> i32,
    key_of: unsafe extern "C" fn(P, usize, W, usize) -> i32,
    layout: unsafe extern "C" fn(u64, W, usize) -> i32,
    tile: unsafe extern "C" fn(P, usize, u64, P, usize, W, usize) -> i32,
    constants: unsafe extern "C" fn(W, usize) -> i32,
    autocorr: unsafe extern "C" fn(P, usize, u64, W, usize) -> i32,
    lattices: unsafe extern "C" fn(P, usize, u64, W, usize) -> i32,
    orient: unsafe extern "C" fn(P, usize, u64, P, usize, W, usize) -> i32,
    grow: unsafe extern "C" fn(P, usize, u64, P, usize, u64, u64, W, usize) -> i32,
    soft: unsafe extern "C" fn(P, usize, u64, P, usize, u64, u64, u64, W, usize) -> i32,
    decode: unsafe extern "C" fn(P, usize, u64, P, usize, u64, u64, u64, W, usize) -> i32,
    fold: unsafe extern "C" fn(P, usize, u64, P, usize, P, usize, P, usize, P, usize, W, usize) -> i32,
    locate: unsafe extern "C" fn(P, usize, P, usize, u64, u64, W, usize) -> i32,
    equalize: unsafe extern "C" fn(P, usize, P, usize, u64, W, usize) -> i32,
    homog: unsafe extern "C" fn(P, usize, u64, P, usize, W, usize) -> i32,
    range: unsafe extern "C" fn(P, usize, u64, u64, u64, W, usize) -> i32,
    math: unsafe extern "C" fn(u64, P, usize, W, usize) -> i32,
    hide: unsafe extern "C" fn(P, usize, u64, u64, P, usize, W, usize) -> i32,
    embed_checked: unsafe extern "C" fn(P, usize, u64, u64, P, usize, P, usize, u64, W, usize) -> i32,
}

impl Fns {
    /// This crate's own exports.
    pub fn reference() -> Fns {
        Fns {
            embed: seam_c::vb_picture_key_embed,
            read: seam_c::vb_picture_key_read,
            read_gray: seam_c::vb_picture_key_read_gray,
            find: seam_c::vb_picture_key_find,
            to_side: seam_c::vb_picture_key_to_side,
            format: seam_c::vb_picture_key_format,
            key_of: seam_c::vb_picture_key_key_of,
            layout: seam_c::vb_picture_key_layout,
            tile: seam_c::vb_picture_key_tile,
            constants: seam_c::vb_picture_key_constants,
            autocorr: seam_c::vb_picture_key_autocorr,
            lattices: seam_c::vb_picture_key_lattices,
            orient: seam_c::vb_picture_key_orient,
            grow: seam_c::vb_picture_key_grow,
            soft: seam_c::vb_picture_key_soft,
            decode: seam_c::vb_picture_key_decode,
            fold: seam_c::vb_picture_key_fold,
            locate: seam_c::vb_picture_key_locate,
            equalize: seam_c::vb_picture_key_equalize,
            homog: seam_c::vb_picture_key_homog,
            range: seam_c::vb_picture_key_range,
            math: seam_c::vb_picture_key_math,
            hide: seam_c::vb_picture_key_hide,
            embed_checked: seam_c::vb_picture_key_embed_checked,
        }
    }

    fn of(lib: &Lib) -> Result<Fns, String> {
        unsafe {
            Ok(Fns {
                embed: lib.sym("vb_picture_key_embed")?,
                read: lib.sym("vb_picture_key_read")?,
                read_gray: lib.sym("vb_picture_key_read_gray")?,
                find: lib.sym("vb_picture_key_find")?,
                to_side: lib.sym("vb_picture_key_to_side")?,
                format: lib.sym("vb_picture_key_format")?,
                key_of: lib.sym("vb_picture_key_key_of")?,
                layout: lib.sym("vb_picture_key_layout")?,
                tile: lib.sym("vb_picture_key_tile")?,
                constants: lib.sym("vb_picture_key_constants")?,
                autocorr: lib.sym("vb_picture_key_autocorr")?,
                lattices: lib.sym("vb_picture_key_lattices")?,
                orient: lib.sym("vb_picture_key_orient")?,
                grow: lib.sym("vb_picture_key_grow")?,
                soft: lib.sym("vb_picture_key_soft")?,
                decode: lib.sym("vb_picture_key_decode")?,
                fold: lib.sym("vb_picture_key_fold")?,
                locate: lib.sym("vb_picture_key_locate")?,
                equalize: lib.sym("vb_picture_key_equalize")?,
                homog: lib.sym("vb_picture_key_homog")?,
                range: lib.sym("vb_picture_key_range")?,
                math: lib.sym("vb_picture_key_math")?,
                hide: lib.sym("vb_picture_key_hide")?,
                embed_checked: lib.sym("vb_picture_key_embed_checked")?,
            })
        }
    }

    /// # Safety
    /// `out` must be valid for `cap` bytes of writing.
    pub unsafe fn call(&self, c: &Case, out: *mut u8, cap: usize) -> i32 {
        let (s, n) = (&c.slices, &c.nums);
        let p = |i: usize| s[i].as_ptr();
        let l = |i: usize| s[i].len();
        match c.op {
            0 => (self.embed)(p(0), l(0), n[0], n[1], p(1), l(1), p(2), l(2), p(3), l(3), n[2], out, cap),
            1 => (self.read)(p(0), l(0), n[0], n[1], p(1), l(1), out, cap),
            2 => (self.read_gray)(p(0), l(0), p(1), l(1), out, cap),
            3 => (self.find)(p(0), l(0), n[0], n[1], out, cap),
            4 => (self.to_side)(p(0), l(0), n[0], n[1], out, cap),
            5 => (self.format)(p(0), l(0), n[0], out, cap),
            6 => (self.key_of)(p(0), l(0), out, cap),
            7 => (self.layout)(n[0], out, cap),
            8 => (self.tile)(p(0), l(0), n[0], p(1), l(1), out, cap),
            9 => (self.constants)(out, cap),
            10 => (self.autocorr)(p(0), l(0), n[0], out, cap),
            11 => (self.lattices)(p(0), l(0), n[0], out, cap),
            12 => (self.orient)(p(0), l(0), n[0], p(1), l(1), out, cap),
            13 => (self.grow)(p(0), l(0), n[0], p(1), l(1), n[1], n[2], out, cap),
            14 => (self.soft)(p(0), l(0), n[0], p(1), l(1), n[1], n[2], n[3], out, cap),
            15 => (self.decode)(p(0), l(0), n[0], p(1), l(1), n[1], n[2], n[3], out, cap),
            16 => (self.fold)(p(0), l(0), n[0], p(1), l(1), p(2), l(2), p(3), l(3), p(4), l(4), out, cap),
            17 => (self.locate)(p(0), l(0), p(1), l(1), n[0], n[1], out, cap),
            18 => (self.equalize)(p(0), l(0), p(1), l(1), n[0], out, cap),
            19 => (self.homog)(p(0), l(0), n[0], p(1), l(1), out, cap),
            20 => (self.range)(p(0), l(0), n[0], n[1], n[2], out, cap),
            21 => (self.math)(n[0], p(0), l(0), out, cap),
            22 => (self.hide)(p(0), l(0), n[0], n[1], p(1), l(1), out, cap),
            23 => (self.embed_checked)(p(0), l(0), n[0], n[1], p(1), l(1), p(2), l(2), n[2], out, cap),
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
        let lib = Lib::load_or_skip("picture_key")?;
        assert_ne!(
            lib.addr("vb_picture_key_read"),
            Some(seam_c::vb_picture_key_read as *const () as usize),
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

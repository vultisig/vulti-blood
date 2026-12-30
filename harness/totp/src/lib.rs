//! The harness for `totp` (seam/totp.h): the operations as a trait, the
//! Rust reference, the same through its C exports, and the Blood library
//! through the same symbols.

pub mod gen;
pub mod seam_c;

use vb_kit::{call_out, Frame, Lib, Out, Trap};
use vulti_core::error::Error;
use vulti_core::totp::{parse_otpauth, Totp};

/// The operations, one method for each function of the seam. `None` is
/// the seam's VB_NONE.
pub trait Ops {
    fn code_at(&self, totp: &[u8], unix_seconds: u64) -> Option<Vec<u8>>;
    fn parse_otpauth(&self, uri: &[u8]) -> Option<Vec<u8>>;
    fn from_secret(&self, secret: &[u8], issuer: &[u8], account: &[u8]) -> Option<Vec<u8>>;
    fn fixed_value(&self, value: &[u8]) -> Option<Vec<u8>>;
    fn owner_marker(&self) -> Option<Vec<u8>>;
    fn is_owner_marker(&self, totp: &[u8]) -> Option<Vec<u8>>;
    fn piece_for(&self, totp: &[u8], x: u64, key: &[u8]) -> Option<Vec<u8>>;
    fn join(&self, a: &[u8], b: &[u8]) -> Option<Vec<u8>>;
}

/// vulti-core's own functions, called directly.
pub struct RustRef;

fn text(b: &[u8]) -> Option<&str> {
    std::str::from_utf8(b).ok()
}

fn stored(b: &[u8]) -> Option<Totp> {
    serde_json::from_str(text(b)?).ok()
}

/// A Totp in its stored form, or the error: seam/totp.h's one byte for each,
/// `None` for BadOtpauth.
fn json(t: Result<Totp, Error>) -> Option<Vec<u8>> {
    match t {
        Ok(t) => Some(serde_json::to_vec(&t).expect("a Totp serialises")),
        Err(e) => error(e),
    }
}

fn error(e: Error) -> Option<Vec<u8>> {
    match e {
        Error::BadOtpauth => None,
        Error::CodeNeedsTwoDevices => Some(vec![2]),
        Error::CodeWithOwner => Some(vec![3]),
        Error::CodeNotSupported => Some(vec![4]),
        _ => panic!("totp gave an error the seam has no answer for"),
    }
}

impl Ops for RustRef {
    fn code_at(&self, totp: &[u8], unix_seconds: u64) -> Option<Vec<u8>> {
        match stored(totp)?.code_at(unix_seconds) {
            Ok((code, remaining)) => {
                let mut f = Frame::new();
                f.u8(1).u32(remaining).str(&code);
                Some(f.into_vec())
            }
            Err(e) => error(e),
        }
    }

    fn parse_otpauth(&self, uri: &[u8]) -> Option<Vec<u8>> {
        json(parse_otpauth(text(uri)?))
    }

    fn from_secret(&self, secret: &[u8], issuer: &[u8], account: &[u8]) -> Option<Vec<u8>> {
        json(Totp::from_secret(text(secret)?, text(issuer)?, text(account)?))
    }

    fn fixed_value(&self, value: &[u8]) -> Option<Vec<u8>> {
        json(Ok(Totp::fixed_value(text(value)?)?))
    }

    fn owner_marker(&self) -> Option<Vec<u8>> {
        json(Ok(Totp::owner_marker()))
    }

    fn is_owner_marker(&self, totp: &[u8]) -> Option<Vec<u8>> {
        Some(vec![stored(totp)?.is_owner_marker() as u8])
    }

    fn piece_for(&self, totp: &[u8], x: u64, key: &[u8]) -> Option<Vec<u8>> {
        let t = stored(totp)?;
        json(t.piece_for(u8::try_from(x).ok()?, key.try_into().ok()?))
    }

    fn join(&self, a: &[u8], b: &[u8]) -> Option<Vec<u8>> {
        json(Totp::join(&stored(a)?, &stored(b)?))
    }
}

type In1 = unsafe extern "C" fn(*const u8, usize, *mut u8, usize) -> i32;
type In1N = unsafe extern "C" fn(*const u8, usize, u64, *mut u8, usize) -> i32;
type In2 = unsafe extern "C" fn(*const u8, usize, *const u8, usize, *mut u8, usize) -> i32;
type In3 = unsafe extern "C" fn(
    *const u8,
    usize,
    *const u8,
    usize,
    *const u8,
    usize,
    *mut u8,
    usize,
) -> i32;
type In1NIn1 =
    unsafe extern "C" fn(*const u8, usize, u64, *const u8, usize, *mut u8, usize) -> i32;
type In0 = unsafe extern "C" fn(*mut u8, usize) -> i32;

/// The seam called through its C symbols: this crate's own exports
/// ([`CSeam::reference`]) or the Blood library's ([`CSeam::blood`]).
pub struct CSeam {
    lib: Option<Lib>,
    code_at: In1N,
    parse_otpauth: In1,
    from_secret: In3,
    fixed_value: In1,
    owner_marker: In0,
    is_owner_marker: In1,
    piece_for: In1NIn1,
    join: In2,
}

impl CSeam {
    pub fn reference() -> CSeam {
        CSeam {
            lib: None,
            code_at: seam_c::vb_totp_code_at,
            parse_otpauth: seam_c::vb_totp_parse_otpauth,
            from_secret: seam_c::vb_totp_from_secret,
            fixed_value: seam_c::vb_totp_fixed_value,
            owner_marker: seam_c::vb_totp_owner_marker,
            is_owner_marker: seam_c::vb_totp_is_owner_marker,
            piece_for: seam_c::vb_totp_piece_for,
            join: seam_c::vb_totp_join,
        }
    }

    /// The library; not built, or not to be loaded, is a panic
    /// ([`vb_kit::Lib::load_or_skip`]).
    pub fn blood() -> Option<CSeam> {
        let lib = Lib::load_or_skip("totp")?;
        assert!(lib.reports_traps(), "the library does not report traps");
        assert_ne!(
            lib.addr("vb_totp_code_at"),
            Some(seam_c::vb_totp_code_at as *const () as usize),
            "the Blood library's symbols resolved to the reference's"
        );
        // The types are seam/totp.h's.
        unsafe {
            Some(CSeam {
                code_at: lib.sym("vb_totp_code_at").unwrap(),
                parse_otpauth: lib.sym("vb_totp_parse_otpauth").unwrap(),
                from_secret: lib.sym("vb_totp_from_secret").unwrap(),
                fixed_value: lib.sym("vb_totp_fixed_value").unwrap(),
                owner_marker: lib.sym("vb_totp_owner_marker").unwrap(),
                is_owner_marker: lib.sym("vb_totp_is_owner_marker").unwrap(),
                piece_for: lib.sym("vb_totp_piece_for").unwrap(),
                join: lib.sym("vb_totp_join").unwrap(),
                lib: Some(lib),
            })
        }
    }

    pub fn take_trap(&self) -> Option<Trap> {
        self.lib.as_ref()?.take_trap()
    }

    pub fn traps(&self) -> u64 {
        self.lib.as_ref().map_or(0, Lib::traps)
    }

    fn call(&self, f: impl FnMut(*mut u8, usize) -> i32) -> Option<Vec<u8>> {
        let out: Out = match &self.lib {
            Some(lib) => lib.call(f),
            None => call_out(f),
        };
        out.into_bytes()
    }
}

/// Each pointer handed over is of a live slice with its own length.
impl Ops for CSeam {
    fn code_at(&self, t: &[u8], at: u64) -> Option<Vec<u8>> {
        self.call(|o, cap| unsafe { (self.code_at)(t.as_ptr(), t.len(), at, o, cap) })
    }

    fn parse_otpauth(&self, u: &[u8]) -> Option<Vec<u8>> {
        self.call(|o, cap| unsafe { (self.parse_otpauth)(u.as_ptr(), u.len(), o, cap) })
    }

    fn from_secret(&self, s: &[u8], i: &[u8], a: &[u8]) -> Option<Vec<u8>> {
        self.call(|o, cap| unsafe {
            (self.from_secret)(
                s.as_ptr(),
                s.len(),
                i.as_ptr(),
                i.len(),
                a.as_ptr(),
                a.len(),
                o,
                cap,
            )
        })
    }

    fn fixed_value(&self, v: &[u8]) -> Option<Vec<u8>> {
        self.call(|o, cap| unsafe { (self.fixed_value)(v.as_ptr(), v.len(), o, cap) })
    }

    fn owner_marker(&self) -> Option<Vec<u8>> {
        self.call(|o, cap| unsafe { (self.owner_marker)(o, cap) })
    }

    fn is_owner_marker(&self, t: &[u8]) -> Option<Vec<u8>> {
        self.call(|o, cap| unsafe { (self.is_owner_marker)(t.as_ptr(), t.len(), o, cap) })
    }

    fn piece_for(&self, t: &[u8], x: u64, k: &[u8]) -> Option<Vec<u8>> {
        self.call(|o, cap| unsafe {
            (self.piece_for)(t.as_ptr(), t.len(), x, k.as_ptr(), k.len(), o, cap)
        })
    }

    fn join(&self, a: &[u8], b: &[u8]) -> Option<Vec<u8>> {
        self.call(|o, cap| unsafe {
            (self.join)(a.as_ptr(), a.len(), b.as_ptr(), b.len(), o, cap)
        })
    }
}

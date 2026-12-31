use p384::{elliptic_curve::{sec1::ToSec1Point, sec1::FromSec1Point, PrimeField}, AffinePoint, ProjectivePoint, Scalar, Sec1Point};
static mut IN: [u8; 256] = [0; 256];
static mut OUT: [u8; 256] = [0; 256];
#[no_mangle] pub extern "C" fn room() -> *mut u8 { &raw mut IN as *mut u8 }
#[no_mangle] pub extern "C" fn made() -> *mut u8 { &raw mut OUT as *mut u8 }
/// d: 48 bytes, big-endian, then a point of 97 bytes: the x of d * point, n times over.
#[no_mangle] pub extern "C" fn ecdh(n: u32) -> i32 { unsafe {
    let i = &*(&raw const IN); let o = &mut *(&raw mut OUT);
    let mut f = p384::FieldBytes::default(); f.copy_from_slice(&i[..48]);
    let Some(d) = Option::<Scalar>::from(Scalar::from_repr(f)) else { return 1 };
    let Ok(e) = Sec1Point::from_bytes(&i[48..145]) else { return 2 };
    for _ in 0..n { let Some(p) = Option::<AffinePoint>::from(AffinePoint::from_sec1_point(&e)) else { return 3 };
        let q = (ProjectivePoint::from(p) * core::hint::black_box(d)).to_affine().to_sec1_point(false); o[..48].copy_from_slice(&q.as_bytes()[1..49]); }
    0 } }

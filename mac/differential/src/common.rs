//! What every part shares: the fixed random source, frames, and writing a case.
//!
//! The functions of vulti-ffi are called as Rust calls them: UniFFI's own
//! packing of arguments and results is not in it. All input is made up.
//!
//! One case: u32 length of the rest, the function's name (u8 length, with 128 added when no
//! argument may be damaged, text), u8 count of byte strings
//! (u32 length, bytes), u8 count of numbers (u64), then what the system's
//! random source gave (u32 length, bytes), then i32 the length of the answer
//! or -1 for none, and the answer, framed as blood-ffi/schema says. Little-endian.

use std::io::Write;
use std::sync::Mutex;
use vulti_ffi::*;

// ------------------------------------------------- the random source, fixed

pub static GIVEN: Mutex<(u64, Vec<u8>)> = Mutex::new((0, Vec::new()));

/// What the next draws give, where a part says so: a zero, a chosen scalar. `None`: as ever.
pub static FORCED: Mutex<std::collections::VecDeque<Option<Vec<u8>>>> = Mutex::new(std::collections::VecDeque::new());

/// In the place of the C library's, for this program: what `OsRng` reads. Not when times are taken (examples/speed.rs).
#[cfg(not(speed))]
#[no_mangle]
pub unsafe extern "C" fn getrandom(buf: *mut u8, len: usize, _flags: u32) -> isize {
    let mut g = GIVEN.lock().unwrap();
    let mut queue = FORCED.lock().unwrap();
    // None is refused while some are chosen: each stays in its place.
    let chosen = !queue.is_empty();
    let forced = queue.pop_front().flatten();
    for i in 0..len {
        // One in 64 draws starts with bytes that no draw takes.
        let refused = !chosen && g.0 % 64 == 0;
        let b = if let Some(f) = &forced { f.get(i).copied().unwrap_or(0) } else if refused { 0xff } else { mix(g.0 * 8 + i as u64) as u8 };
        *buf.add(i) = b;
        g.1.push(b);
    }
    g.0 += 1;
    len as isize
}

/// macOS's `OsRng` reads this one.
#[cfg(all(target_os = "macos", not(speed)))]
#[no_mangle]
pub unsafe extern "C" fn getentropy(buf: *mut u8, len: usize) -> i32 { getrandom(buf, len, 0); 0 }

pub fn mix(x: u64) -> u64 {
    let mut z = x.wrapping_add(0x9E37_79B9_7F4A_7C15).wrapping_mul(0xBF58_476D_1CE4_E5B9);
    z = (z ^ (z >> 27)).wrapping_mul(0x94D0_49BB_1331_11EB);
    z ^ (z >> 31)
}

pub struct Rng(pub u64);
impl Rng {
    pub fn next(&mut self) -> u64 {
        self.0 = self.0.wrapping_add(1);
        mix(mix(self.0))
    }
    pub fn below(&mut self, n: u64) -> u64 { self.next() % n }
    pub fn chance(&mut self, one_in: u64) -> bool { self.below(one_in) == 0 }
    pub fn pick_of<'a, T>(&mut self, of: &'a [T]) -> &'a T { &of[self.below(of.len() as u64) as usize] }
    pub fn pick<'a, T: ?Sized>(&mut self, of: &[&'a T]) -> &'a T { of[self.below(of.len() as u64) as usize] }
}

// ---------------------------------------------------------------- frames

#[derive(Default)]
pub struct F(pub Vec<u8>);
impl F {
    pub fn u8(mut self, v: u8) -> F { self.0.push(v); self }
    pub fn bit(self, v: bool) -> F { self.u8(v as u8) }
    pub fn u32(mut self, v: u32) -> F { self.0.extend(v.to_le_bytes()); self }
    pub fn u64(mut self, v: u64) -> F { self.0.extend(v.to_le_bytes()); self }
    pub fn s(self, v: &str) -> F { self.b(v.as_bytes()) }
    pub fn b(mut self, v: &[u8]) -> F { self.0.extend((v.len() as u32).to_le_bytes()); self.0.extend(v); self }
    pub fn totp(self, t: &Totp) -> F {
        let a = match t.algorithm { TotpAlgorithm::Sha1 => 0, TotpAlgorithm::Sha256 => 1, TotpAlgorithm::Sha512 => 2 };
        self.s(&t.secret).s(&t.issuer).s(&t.account).u8(t.digits).u32(t.period).u8(a).u8(t.piece).bit(t.alone).bit(t.fixed)
    }
}

pub type Answer = Option<Vec<u8>>;

/// A result that can be an error: 0 and the result, or the error's number.
pub fn or_error<T>(r: Result<T, VultiError>, ok: impl Fn(F, &T) -> F) -> Answer {
    Some(match r {
        Ok(v) => ok(F::default().u8(0), &v).0,
        // serde_json's words have a line and a column, which Blood does not make: any of them is one word here.
        Err(VultiError::Malformed { reason }) if reason.contains(" at line ") => F::default().u8(1).s("the JSON does not read").0,
        Err(VultiError::Malformed { reason }) => F::default().u8(1).s(&reason).0,
        Err(VultiError::NotEnoughDevices) => F::default().u8(5).0,
        Err(VultiError::BadPeer { device, reason }) => F::default().u8(6).u8(device).s(&reason).0,
        Err(VultiError::DeviceKey { reason }) => F::default().u8(7).s(&reason).0,
        Err(VultiError::UnknownDevice) => F::default().u8(8).0,
        Err(VultiError::HandshakeFailed) => F::default().u8(9).0,
        Err(VultiError::StaleShare) => F::default().u8(10).0,
        Err(VultiError::NeedsSecondDevice) => F::default().u8(2).0,
        Err(VultiError::NotFound) => F::default().u8(4).0,
        Err(VultiError::Other { reason }) => F::default().u8(3).s(&reason).0,
    })
}

/// What the C test puts the number of the object in place `at` for, as an
/// argument; and as an answer of 9 bytes, where it keeps the number it got.
pub fn object(at: u8) -> u64 { 0x0B1E_C70B_1EC7_0B00 | at as u64 }
pub fn makes(at: u8) -> Answer { Some(F::default().u8(0).u64(object(at)).0) }
/// What a call says of an object that is not there.
pub fn closed(name: &str, bytes: &[&[u8]], numbers: &[u64]) { put(name, bytes, numbers, -3, &[]); }
/// Ends it, and asks again.
pub fn ends(at: u8) { case("object_end", &[], &[object(at)], Some(vec![1])); closed("object_end", &[], &[object(at)]); }

pub fn case(name: &str, bytes: &[&[u8]], numbers: &[u64], answer: Answer) {
    let length = answer.as_ref().map_or(-1, |a| a.len() as i32);
    put(name, bytes, numbers, length, &answer.unwrap_or_default());
}

/// A case of a call that changes its object, which the cases after it look at: the C test does not call
/// it again with a damaged argument, which would change the object too.
pub fn changes(name: &str, bytes: &[&[u8]], numbers: &[u64], answer: Answer) {
    let length = answer.as_ref().map_or(-1, |a| a.len() as i32);
    put_as(name, 0x80, bytes, numbers, length, &answer.unwrap_or_default());
}

fn put(name: &str, bytes: &[&[u8]], numbers: &[u64], length: i32, answer: &[u8]) { put_as(name, 0, bytes, numbers, length, answer) }

fn put_as(name: &str, flag: u8, bytes: &[&[u8]], numbers: &[u64], length: i32, answer: &[u8]) {
    let random = std::mem::take(&mut GIVEN.lock().unwrap().1);
    let mut f = F::default().u8(name.len() as u8 | flag);
    f.0.extend(name.as_bytes());
    f = f.u8(bytes.len() as u8);
    for b in bytes { f = f.b(b); }
    f = f.u8(numbers.len() as u8);
    for n in numbers { f = f.u64(*n); }
    f = f.b(&random);
    f.0.extend(length.to_le_bytes());
    f.0.extend(answer);
    let mut out = std::io::stdout().lock();
    out.write_all(&(f.0.len() as u32).to_le_bytes()).unwrap();
    out.write_all(&f.0).unwrap();
}

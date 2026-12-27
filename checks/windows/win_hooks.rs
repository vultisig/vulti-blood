//! The fixed random source and clock of mac/differential, on Windows. There the C library's functions of the same name are replaced; here what the program
//! imports is: the entries of its own table for ProcessPrng and BCryptGenRandom (what getrandom 0.4 and 0.2 and the standard library call) and for the
//! system's time. checks/windows/cases_win.py puts it in. For the cases alone.
use std::ffi::{c_char, c_void, CStr};
extern "system" {
    fn GetModuleHandleW(name: *const u16) -> *mut u8;
    fn VirtualProtect(at: *mut c_void, n: usize, how: u32, was: *mut u32) -> i32;
    fn GetSystemTimeAsFileTime(to: *mut u64);
}
unsafe extern "system" fn process_prng(to: *mut u8, n: usize) -> i32 { crate::common::getrandom(to, n, 0); 1 }
unsafe extern "system" fn bcrypt_gen_random(_g: *mut c_void, to: *mut u8, n: u32, _how: u32) -> i32 { crate::common::getrandom(to, n as usize, 0); 0 }
unsafe extern "system" fn time(to: *mut u64) {
    let at = crate::items::CLOCK.load(std::sync::atomic::Ordering::Relaxed);
    if at == i64::MIN { GetSystemTimeAsFileTime(to) } else { // From 1601 to the year 30828: Windows has no other times.
        *to = (at.clamp(-11_644_473_600, 910_692_730_085) + 11_644_473_600) as u64 * 10_000_000 }
}
unsafe fn u32_at(p: *const u8) -> usize { (p as *const u32).read_unaligned() as usize }
pub fn install() {
    let mut put = 0;
    unsafe {
        let base = GetModuleHandleW(std::ptr::null());
        let optional = base.add(u32_at(base.add(0x3c)) + 24);
        let mut d = base.add(u32_at(optional.add(120)));          // the import directory of a 64-bit program
        while u32_at(d.add(12)) != 0 {
            let (mut names, mut slots) = (base.add(u32_at(d)) as *const u64, base.add(u32_at(d.add(16))) as *mut usize);
            while *names != 0 {
                if *names >> 63 == 0 {
                    let new = match CStr::from_ptr(base.add(*names as usize + 2) as *const c_char).to_bytes() {
                        b"ProcessPrng" => process_prng as *const () as usize, b"BCryptGenRandom" => bcrypt_gen_random as *const () as usize, b"GetSystemTimePreciseAsFileTime" => time as *const () as usize, _ => 0,
                    };
                    let mut was = 0;
                    if new != 0 { assert!(VirtualProtect(slots as *mut c_void, 8, 4, &mut was) != 0); slots.write_volatile(new); VirtualProtect(slots as *mut c_void, 8, was, &mut was); put += 1; }
                }
                names = names.add(1); slots = slots.add(1);
            }
            d = d.add(20);
        }
    }
    assert!(put >= 2, "the program imports neither the random source nor the clock by the names that are known");
}

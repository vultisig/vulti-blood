//! A search of this process's own memory for a run of bytes: every page that
//! is mapped readable and writable and is in core (heaps, stacks, data), the
//! dead part of the stacks below their stack pointers included.
//!
//! The needle is given MASKED, every byte XOR 0xff, so that the search does
//! not itself put the bytes it looks for into memory.
//!
//! Limits: registers are not memory and are not seen; a page that was swapped
//! out, or mapped read-only, is not searched; another thread that maps or
//! unmaps while this runs could crash it (the test that uses it runs alone).

use std::ffi::{c_char, c_int, c_void};

#[cfg(target_os = "macos")]
extern "C" {
    static mach_task_self_: u32;
    fn mach_vm_region(
        task: u32, addr: *mut u64, size: *mut u64, flavor: c_int, info: *mut c_int, count: *mut u32, object: *mut u32,
    ) -> c_int;
}
extern "C" {
    fn mincore(addr: *const c_void, len: usize, vec: *mut c_char) -> c_int;
    fn getpagesize() -> c_int;
}

#[cfg(target_os = "macos")]
const VM_REGION_BASIC_INFO_64: c_int = 9;

#[derive(Debug, Clone, Copy)]
pub struct Hit {
    pub addr: usize,
    /// Within 8 MiB of the caller's stack pointer: this thread's stack.
    pub on_this_stack: bool,
}

pub struct Scanned {
    pub hits: Vec<Hit>,
    pub bytes: usize,
    pub regions: usize,
}

/// The masked form of bytes given as hex text, made without the bytes
/// themselves ever lying in memory.
pub fn masked_of_hex(hex: &[u8]) -> Vec<u8> {
    let d = |c: u8| (c as char).to_digit(16).expect("hex") as u8;
    hex.chunks(2).map(|p| !((d(p[0]) << 4) | d(p[1]))).collect()
}

fn search(base: usize, len: usize, masked: &[u8], here: usize, hits: &mut Vec<Hit>) {
    if len < masked.len() {
        return;
    }
    let mem = unsafe { std::slice::from_raw_parts(base as *const u8, len) };
    let first = !masked[0];
    let own = masked.as_ptr() as usize;
    let mut i = 0;
    while i + masked.len() <= len {
        if mem[i] == first && mem[i..i + masked.len()].iter().zip(masked).all(|(a, m)| *a ^ 0xff == *m) {
            let addr = base + i;
            // (A needle of 0xff-symmetric bytes could match its own masked copy.)
            if addr != own {
                hits.push(Hit { addr, on_this_stack: addr.abs_diff(here) < (8 << 20) });
            }
        }
        i += 1;
    }
}

/// Every region mapped readable and writable, as (address, size).
#[cfg(target_os = "macos")]
fn regions() -> Vec<(usize, usize)> {
    let task = unsafe { mach_task_self_ };
    let mut out = Vec::new();
    let mut addr: u64 = 0;
    loop {
        let mut size: u64 = 0;
        let mut info = [0 as c_int; 16];
        let mut count: u32 = 9;
        let mut object: u32 = 0;
        if unsafe { mach_vm_region(task, &mut addr, &mut size, VM_REGION_BASIC_INFO_64, info.as_mut_ptr(), &mut count, &mut object) } != 0 {
            break;
        }
        if info[0] & 3 == 3 && size > 0 {
            out.push((addr as usize, size as usize));
        }
        addr += size;
    }
    out
}

/// The same from /proc/self/maps. The kernel's own [vvar]-like regions are
/// not rw, so none of them is listed.
#[cfg(target_os = "linux")]
fn regions() -> Vec<(usize, usize)> {
    let maps = std::fs::read_to_string("/proc/self/maps").expect("/proc/self/maps");
    maps.lines()
        .filter_map(|l| {
            let mut w = l.split_whitespace();
            let (range, perms) = (w.next()?, w.next()?);
            let (from, to) = range.split_once('-')?;
            let (from, to) = (usize::from_str_radix(from, 16).ok()?, usize::from_str_radix(to, 16).ok()?);
            perms.starts_with("rw").then_some((from, to - from))
        })
        .collect()
}

/// Every place in writable memory where the unmasked needle lies.
pub fn find(masked: &[u8]) -> Scanned {
    let marker = 0u8;
    let here = &marker as *const u8 as usize;
    let page = unsafe { getpagesize() } as usize;
    let mut out = Scanned { hits: Vec::new(), bytes: 0, regions: 0 };
    let mut core: Vec<c_char> = Vec::new();
    for (addr, size) in regions() {
        let pages = size.div_ceil(page);
        core.clear();
        core.resize(pages, 0);
        if unsafe { mincore(addr as *const c_void, size, core.as_mut_ptr()) } == 0 {
            out.regions += 1;
            // Runs of pages that are in core.
            let mut p = 0;
            while p < pages {
                if core[p] & 1 == 0 {
                    p += 1;
                    continue;
                }
                let start = p;
                while p < pages && core[p] & 1 != 0 {
                    p += 1;
                }
                let (base, len) = (addr + start * page, (p - start) * page);
                out.bytes += len;
                search(base, len, masked, here, &mut out.hits);
            }
        }
    }
    out
}

/// Overwrites a buffer of the harness's own with zeros that stay written.
pub fn wipe(buf: &mut [u8]) {
    for b in buf.iter_mut() {
        unsafe { std::ptr::write_volatile(b, 0) };
    }
    std::sync::atomic::compiler_fence(std::sync::atomic::Ordering::SeqCst);
}

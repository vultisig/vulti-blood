//! The Blood library leaves nothing it read in the heap: after each call the
//! process's own memory is searched for the holder's name, number and dates.
//! macOS only. (The reference has its own test, vulti-core's idscan_wipe.rs.)
//!
//! The stack is not searched: strings of up to 23 bytes live in place in a
//! frame, and moving one leaves its old place as it was until the next call
//! writes over it (blood/idscan/HARDENING.md, "What remains").
#![cfg(target_os = "macos")]

use std::ffi::{c_int, c_void};
use vb_idscan::BloodSeam;

extern "C" {
    static mach_task_self_: u32;
    fn mach_vm_region(task: u32, at: *mut u64, size: *mut u64, flavor: c_int, info: *mut i32, count: *mut u32, name: *mut u32) -> c_int;
    fn mach_vm_read_overwrite(task: u32, at: u64, size: u64, to: u64, read: *mut u64) -> c_int;
    fn pthread_self() -> *mut c_void;
    fn pthread_get_stackaddr_np(thread: *mut c_void) -> *mut c_void;
    fn pthread_get_stacksize_np(thread: *mut c_void) -> usize;
}

/// This file's text is never in the memory searched: only its bits turned.
const fn turned<const N: usize>(s: &[u8; N]) -> [u8; N] {
    let (mut out, mut i) = ([0; N], 0);
    while i < N {
        out[i] = s[i] ^ 0x55;
        i += 1;
    }
    out
}

macro_rules! hidden {
    ($($s:literal),* $(,)?) => { [$({ const T: &[u8] = &turned($s); T }),*] };
}

fn plain(line: &[u8]) -> Vec<u8> {
    line.iter().map(|b| b ^ 0x55).collect()
}

fn frame(lines: &[&[u8]]) -> Vec<u8> {
    let mut out = Vec::with_capacity(4096);
    out.extend((lines.len() as u32).to_le_bytes());
    for l in lines {
        out.extend((l.len() as u32).to_le_bytes());
        out.extend(l.iter().map(|b| b ^ 0x55));
    }
    assert!(out.len() < 4096);
    out
}

fn wipe(v: &mut [u8]) {
    for b in v {
        unsafe { std::ptr::write_volatile(b, 0) }
    }
}

/// How often each word (turned, upper case) is in the writable memory, in
/// either case, but for this thread's stack and `buf`.
fn search(words: &[&[u8]], buf: &mut [u8]) -> Vec<usize> {
    let mut found = vec![0; words.len()];
    let own = buf.as_mut_ptr() as u64;
    let (top, stack) = unsafe { (pthread_get_stackaddr_np(pthread_self()) as u64, pthread_get_stacksize_np(pthread_self()) as u64) };
    // The bytes a word can start with.
    let mut first = [false; 256];
    for w in words {
        first[(w[0] ^ 0x55) as usize] = true;
        first[(w[0] ^ 0x55).to_ascii_lowercase() as usize] = true;
    }
    let mut at = 0u64;
    loop {
        let (mut size, mut info, mut count, mut name) = (0u64, [0i32; 9], 9u32, 0u32);
        if unsafe { mach_vm_region(mach_task_self_, &mut at, &mut size, 9, info.as_mut_ptr(), &mut count, &mut name) } != 0 {
            return found;
        }
        let skip = (at..at + size).contains(&own) || (at < top && at + size > top - stack);
        // Readable and writable, and not a reserved range.
        if !skip && info[0] & 3 == 3 && size < 1 << 30 {
            let mut off = 0;
            while off < size {
                let mut n = 0;
                let ask = (size - off).min(buf.len() as u64);
                if unsafe { mach_vm_read_overwrite(mach_task_self_, at + off, ask, own, &mut n) } == 0 {
                    let read = &buf[..n as usize];
                    let mut i = 0;
                    while i < read.len() {
                        if first[read[i] as usize] {
                            for (w, f) in words.iter().zip(&mut found) {
                                let same = read[i..].iter().zip(*w).all(|(a, b)| a.to_ascii_uppercase() == b ^ 0x55);
                                *f += (same && read.len() - i >= w.len()) as usize;
                            }
                        }
                        i += 1;
                    }
                }
                off += buf.len() as u64 - 64;
            }
        }
        at += size;
    }
}

#[test]
fn nothing_read_is_left_in_the_heap() {
    let Some(blood) = BloodSeam::load_or_skip() else {
        return;
    };
    let words = hidden![b"KSVANHILDUR", b"RIKSSONSDOT", b"98902C3", b"740812", b"1974-08-12", b"2030-04-15"];
    let zone = hidden![b"P<UTORIKSSONSDOTTIRX<<SVANHILDURKSVANHILDUR<", b"L898902C36UTO7408122F3004157<<<<<<<<<<<<<<04"];
    let code = hidden![b"ANSI 636014DLDAQL898902C3\nDCSRIKSSONSDOTTIRX\nDACSVANHILDURKSVANHILDUR\nDBB08121974\nDBA04152030\n"];
    let card = hidden![b"DRIVER LICENCE", b"RIKSSONSDOTTIRX  KSVANHILDUR", b"LICENCE NO 98902C3", b"DOB 12/08/1974", b"EXPIRY 15/04/2030"];
    let (mut buf, mut out) = (vec![0u8; 1 << 20], vec![0u8; 4096]);

    // The search finds what is there.
    let mut copy = std::hint::black_box(plain(words[0]));
    assert!(search(&words, &mut buf)[0] >= 1);
    wipe(&mut copy);
    assert_eq!(search(&words, &mut buf), [0; 6], "before a call");

    let (o, n) = (out.as_mut_ptr(), out.len());
    let mut none = frame(&[]);
    for what in ["mrz", "aamva", "printed", "printed, lines not framed right"] {
        let mut a = match what {
            "mrz" => frame(&zone),
            "aamva" => plain(code[0]),
            _ => frame(&card),
        };
        let cut = a.len() - if what.ends_with("right") { 1 } else { 0 };
        let got = unsafe {
            match what {
                "mrz" => (blood.mrz)(a.as_ptr(), cut, 1_798_070_400, o, n),
                "aamva" => (blood.aamva)(a.as_ptr(), cut, o, n),
                _ => (blood.printed)(a.as_ptr(), cut, none.as_ptr(), none.len(), o, n),
            }
        };
        assert_eq!(got > 100, cut == a.len(), "{what}: returned {got}");
        wipe(&mut a);
        wipe(&mut out);
        assert_eq!(search(&words, &mut buf), [0; 6], "after {what}: copies left");
    }
    wipe(&mut none);
}

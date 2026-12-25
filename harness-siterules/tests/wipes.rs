//! A name and a password before the `@` of an address: whether any of it is left
//! in the process's writable memory after a call. Linux. Registers are not
//! looked at.
#![cfg(target_os = "linux")]
use vs_siterules::OPS;

extern "C" {
    fn vs_call(op: i64, i: *const u8, il: usize, o: *mut u8, ol: usize) -> i64;
}
const MASK: u8 = 0x5a;

fn zero(b: &mut [u8]) {
    b.iter_mut().for_each(|x| unsafe { std::ptr::write_volatile(x, 0) });
}

/// Runs of eight bytes or more of the masked text, on this thread's stack and
/// elsewhere.
#[inline(never)]
fn left(masked: &[u8]) -> (usize, usize) {
    let here = &masked as *const _ as usize;
    let maps = std::fs::read_to_string("/proc/self/maps").unwrap();
    let mut found = (0, 0);
    for l in maps.lines().filter(|l| l.contains(" rw") && !l.contains("[v")) {
        let (a, b) = l.split(' ').next().unwrap().split_once('-').unwrap();
        let (a, b) = (usize::from_str_radix(a, 16).unwrap(), usize::from_str_radix(b, 16).unwrap());
        for p in a..b - 8 {
            let at = |i: usize| unsafe { std::ptr::read_volatile((p + i) as *const u8) } ^ MASK;
            let first = at(0);
            if (0..=masked.len() - 8).any(|k| masked[k] == first && (1..8).all(|i| masked[k + i] == at(i))) {
                if (a..b).contains(&here) { found.0 += 1 } else { found.1 += 1 }
            }
        }
    }
    found
}

#[test]
fn a_password_in_an_address_is_not_left() {
    // On a thread whose stack is its own and small; the text is made masked.
    let run = || {
        let mut x = 0x1234_5678u32;
        let masked: Vec<u8> = (0..40)
            .map(|_| {
                x = x.wrapping_mul(1_664_525).wrapping_add(1_013_904_223);
                (b'a' + (x >> 24) as u8 % 26) ^ MASK
            })
            .collect();
        let mut input = [0u8; 128];
        let mut out = [0u8; 512];
        let fill = |input: &mut [u8; 128]| {
            input[..8].copy_from_slice(b"https://");
            for (i, m) in masked.iter().enumerate() {
                unsafe { std::ptr::write_volatile(&mut input[8 + i], m ^ MASK) };
            }
            let end = b"@login.bank.co.uk/x";
            input[48..48 + end.len()].copy_from_slice(end);
            48 + end.len()
        };
        let n = fill(&mut input);
        assert!(left(&masked).0 >= 33, "a planted copy is not seen");
        for op in [10usize, 11, 12, 14, 17, 18] {
            fill(&mut input);
            let r = unsafe { vs_call(op as i64, input.as_ptr(), n, out.as_mut_ptr(), out.len()) };
            assert!(r > 0);
            zero(&mut input);
            // `from_text` gives the address itself.
            zero(&mut out);
            let (stack, elsewhere) = left(&masked);
            println!("{}: pieces of eight bytes on the stack {stack}, elsewhere {elsewhere}", OPS[op]);
            assert_eq!((stack, elsewhere), (0, 0), "{}", OPS[op]);
        }
    };
    std::thread::Builder::new().stack_size(1 << 20).spawn(run).unwrap().join().unwrap();
}

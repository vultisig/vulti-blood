// For the `secrets` programs of the harnesses (included by path): what is left
// in the heap of the Blood library, looked at in place of the stack.
//
//   VC_HEAP=1 MALLOC_ARENA_MAX=1 MALLOC_MMAP_THRESHOLD_=1073741824 MALLOC_TOP_PAD_=67108864 secrets residue
//
// Blood has an allocator of its own. With those settings all that Rust
// allocates, the secrets looked for among it, lies in the one region Linux
// calls [heap]; every other nameless one that can be written, but for the
// stacks, is Blood's. What stands there after a call is put where the copy of
// the stack would be, so the program's own search and table are used. The
// column of Rust means nothing then. What an earlier call left is found again.

static ON: std::sync::atomic::AtomicBool = std::sync::atomic::AtomicBool::new(false);

extern "C" {
    fn mmap(at: *mut u8, n: usize, prot: i32, flags: i32, fd: i32, off: i64) -> *mut u8;
    fn munmap(at: *mut u8, n: usize) -> i32;
}

/// After the program's controls, which are of the stack: from here on the heap
/// is looked at, if VC_HEAP=1. Controls of its own: 32 bytes in a nameless page
/// are found, and gone they are not.
pub fn start() {
    use std::sync::atomic::Ordering::SeqCst;
    if std::env::var_os("VC_HEAP").is_none() { return }
    ON.store(true, SeqCst);
    let mark: Vec<u8> = (0..32).map(|i| i * 7 + 3).collect();
    let mut copy = vec![0u8; 1 << 20];
    let found = |copy: &mut [u8]| { instead(copy); copy.windows(32).filter(|w| *w == mark).count() };
    assert_eq!(found(&mut copy), 0);
    unsafe {
        // Readable and writable; private and nameless. Linux.
        let page = mmap(std::ptr::null_mut(), 4096, 3, 0x22, -1, 0);
        assert!(page as isize > 0);
        std::ptr::copy_nonoverlapping(mark.as_ptr(), page.add(100), 32);
        assert_eq!(found(&mut copy), 1, "what stands in the heap is not found");
        munmap(page, 4096);
    }
    assert_eq!(found(&mut copy), 0);
    println!("heap: a planted secret is found");
}

/// False, and nothing done, before `start` with VC_HEAP=1.
#[inline(never)]
pub fn instead(copy: &mut [u8]) -> bool {
    use std::io::Write;
    if !ON.load(std::sync::atomic::Ordering::SeqCst) { return false }
    for (name, want) in [("MALLOC_ARENA_MAX", "1"), ("MALLOC_MMAP_THRESHOLD_", "1073741824")] {
        assert_eq!(std::env::var(name).as_deref(), Ok(want), "see harness-ct/heap.rs");
    }
    let here = std::ptr::addr_of!(copy) as usize;
    let maps = std::fs::read_to_string("/proc/self/maps").unwrap();
    // The first line stays: the callers ask that the far end was not reached.
    let (mut at, mut looked) = (4096, 0);
    copy.fill(0xa5);
    for l in maps.lines() {
        let w: Vec<&str> = l.split_whitespace().collect();
        let (a, b) = w[0].split_once('-').unwrap();
        let (a, b) = (usize::from_str_radix(a, 16).unwrap(), usize::from_str_radix(b, 16).unwrap());
        if !w[1].starts_with("rw") || w.len() > 5 || (a..b).contains(&here) { continue }
        looked += b - a;
        // Lines of 64 bytes that are not all zero, one after another: what
        // goes over a line's end stays whole unless a line between is empty.
        for p in (a..b).step_by(64) {
            let line = unsafe { std::ptr::read_volatile(p as *const [u8; 64]) };
            if line == [0; 64] { continue }
            assert!(at + 64 <= copy.len(), "more in Blood's heap than there is room for");
            copy[at..at + 64].copy_from_slice(&line);
            at += 64;
        }
    }
    let _ = writeln!(std::io::stderr(), "heap: {} KiB looked at, {} not empty", looked >> 10, (at - 4096) >> 10);
    true
}

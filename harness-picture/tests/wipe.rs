//! The decoder's path table, from which a key can be read off, is wiped
//! before it is freed: an allocator that looks at every block of the
//! table's size as it comes back. (The reference only: the Blood library
//! has its own allocator, which this cannot watch.)

use std::alloc::{GlobalAlloc, Layout, System};
use std::sync::atomic::{AtomicUsize, Ordering::SeqCst};
use vb_picture::picture::hidden::conv;

struct Watch;
static SIZE: AtomicUsize = AtomicUsize::new(usize::MAX);
static SEEN: AtomicUsize = AtomicUsize::new(0);
static DIRTY: AtomicUsize = AtomicUsize::new(0);

unsafe impl GlobalAlloc for Watch {
    unsafe fn alloc(&self, l: Layout) -> *mut u8 {
        System.alloc(l)
    }
    unsafe fn alloc_zeroed(&self, l: Layout) -> *mut u8 {
        System.alloc_zeroed(l)
    }
    unsafe fn dealloc(&self, p: *mut u8, l: Layout) {
        if l.size() == SIZE.load(SeqCst) {
            SEEN.fetch_add(1, SeqCst);
            let left = (0..l.size()).filter(|&i| p.add(i).read_volatile() != 0).count();
            DIRTY.fetch_add(left, SeqCst);
        }
        System.dealloc(p, l)
    }
}

#[global_allocator]
static ALLOC: Watch = Watch;

#[test]
fn the_path_table_is_wiped() {
    let msg: Vec<u8> = (0..160).map(|i| (i * 7 % 5 % 2) as u8).collect();
    let soft: Vec<f32> = conv::encode(&msg).iter().map(|&c| if c == 1 { 1.0 } else { -1.0 }).collect();
    SIZE.store(soft.len() / 3 * 64, SeqCst);
    let bits = conv::decode(&soft);
    SIZE.store(usize::MAX, SeqCst);
    assert_eq!(bits, msg);
    assert_eq!(SEEN.load(SeqCst), 1, "the table was not seen");
    assert_eq!(DIRTY.load(SeqCst), 0, "bytes of the table left");
}

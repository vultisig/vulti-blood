//! The handle table: what the seam keeps for a caller that cannot keep it.
//!
//! A handle is `serial << 12 | slot`. The serial is one counter for all
//! handles, from a random start, so it is the slot's generation (a released
//! handle never works again, whoever has the slot now), a number nobody can
//! guess from outside the process, and the order handles were made in
//! (`vc_mark`).
//!
//! The lock is held to look a handle up, never while an operation runs: the
//! operation holds a reference of its own. So a handle released on another
//! thread meanwhile stays whole until that operation ends, and is wiped then.

use crate::{Code, VC_BAD_HANDLE, VC_FULL, VC_NO_RANDOM, VC_WRONG_KIND};
use sha2::Sha256;
use std::sync::{Arc, Mutex, MutexGuard};
use zeroize::Zeroizing;

const SLOT_BITS: u32 = 12;
/// How many handles there can be at once.
pub const SLOTS: usize = 1 << SLOT_BITS;
/// Serials stay under this, so that a handle is a positive `int64_t`.
const SERIALS: u64 = 1 << (63 - SLOT_BITS);

/// What a handle stands for.
pub enum Kind {
    /// A key for a cipher or a MAC. `exportable` when the format it belongs
    /// to stores it (a file's key).
    Key { bytes: Zeroizing<Vec<u8>>, exportable: bool },
    /// A device key's answer: the shared point's x-coordinate.
    Shared(Zeroizing<Vec<u8>>),
    /// A device's key-agreement key, by whoever holds it.
    Device(Box<dyn vulti_core::quick::DeviceKey + Send + Sync>),
    /// A hash that is not finished yet; none once it is.
    Hash(Mutex<Option<HashState>>),
}

/// A running SHA-256, wiped when dropped: its last block is the message's.
pub struct HashState(pub Sha256);

impl Drop for HashState {
    fn drop(&mut self) {
        // One byte at a time writes every place of the block buffer once,
        // wherever it stands (a longer update can go past the buffer and
        // leave what is in it); then the chaining value starts anew.
        use sha2::Digest;
        for _ in 0..64 {
            self.0.update([0u8]);
        }
        self.0.reset();
        std::hint::black_box(&mut self.0);
    }
}

struct Slot {
    serial: u64,
    thread: u64,
    what: Arc<Kind>,
}

struct Table {
    next: u64,
    slots: Vec<Option<Slot>>,
    free: Vec<u16>,
}

static TABLE: Mutex<Option<Table>> = Mutex::new(None);

fn lock() -> MutexGuard<'static, Option<Table>> {
    // Nothing between lock and unlock leaves the table half changed.
    TABLE.lock().unwrap_or_else(|p| p.into_inner())
}

fn thread_number() -> u64 {
    use std::sync::atomic::{AtomicU64, Ordering};
    static NEXT: AtomicU64 = AtomicU64::new(1);
    thread_local!(static ME: u64 = NEXT.fetch_add(1, Ordering::Relaxed));
    ME.with(|n| *n)
}

fn made(t: &mut Option<Table>) -> Result<&mut Table, Code> {
    if t.is_none() {
        let mut b = [0u8; 8];
        getrandom::fill(&mut b).map_err(|_| VC_NO_RANDOM)?;
        *t = Some(Table {
            // Room for 2^50 handles before the serials run out.
            next: 1 + u64::from_le_bytes(b) % (SERIALS / 2),
            slots: (0..SLOTS).map(|_| None).collect(),
            free: (0..SLOTS as u16).rev().collect(),
        });
    }
    Ok(t.as_mut().expect("made just now"))
}

/// A handle for `what`. When there is no room, `what` is wiped.
pub fn add(what: Kind) -> Result<i64, Code> {
    let mut guard = lock();
    let t = made(&mut guard)?;
    if t.next >= SERIALS {
        return Err(VC_FULL);
    }
    let slot = t.free.pop().ok_or(VC_FULL)?;
    let serial = t.next;
    t.next += 1;
    t.slots[slot as usize] = Some(Slot { serial, thread: thread_number(), what: Arc::new(what) });
    Ok((serial << SLOT_BITS | slot as u64) as i64)
}

fn find(t: &Option<Table>, handle: u64) -> Result<(usize, &Slot), Code> {
    let slot = handle as usize & (SLOTS - 1);
    let held = t.as_ref().and_then(|t| t.slots[slot].as_ref());
    match held {
        Some(s) if s.serial == handle >> SLOT_BITS => Ok((slot, s)),
        _ => Err(VC_BAD_HANDLE),
    }
}

/// What `handle` stands for, kept whole until the result is dropped.
pub fn get(handle: u64) -> Result<Arc<Kind>, Code> {
    find(&lock(), handle).map(|(_, s)| s.what.clone())
}

pub fn release(handle: u64) -> Result<(), Code> {
    let mut guard = lock();
    let (slot, _) = find(&guard, handle)?;
    let t = guard.as_mut().expect("a handle was found in it");
    let gone = t.slots[slot].take();
    t.free.push(slot as u16);
    // A device's own code can run when it is dropped: not under the lock.
    drop(guard);
    drop(gone);
    Ok(())
}

/// The serial the next handle gets.
pub fn mark() -> Result<i64, Code> {
    let mut guard = lock();
    made(&mut guard).map(|t| t.next as i64)
}

/// Releases what this thread made since `mark`; how many.
pub fn release_since(mark: u64) -> i64 {
    let me = thread_number();
    let mut guard = lock();
    let Some(t) = guard.as_mut() else { return 0 };
    let mut gone = Vec::new();
    for (i, s) in t.slots.iter_mut().enumerate() {
        if s.as_ref().is_some_and(|s| s.thread == me && s.serial >= mark) {
            gone.push(s.take());
            t.free.push(i as u16);
        }
    }
    drop(guard);
    gone.len() as i64
}

/// How many handles there are.
pub fn live() -> i64 {
    lock().as_ref().map_or(0, |t| (SLOTS - t.free.len()) as i64)
}

impl Kind {
    pub fn key(&self) -> Result<&[u8], Code> {
        match self {
            Kind::Key { bytes, .. } => Ok(bytes),
            _ => Err(VC_WRONG_KIND),
        }
    }
    pub fn shared(&self) -> Result<&[u8], Code> {
        match self {
            Kind::Shared(z) => Ok(z),
            _ => Err(VC_WRONG_KIND),
        }
    }
}

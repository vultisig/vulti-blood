//! The desktop app's agent tools in Blood (blood/helpers/agent/desk*.blood)
//! against the core's own (`vulti_core::agent_tools`, pinned in Cargo.toml).
//!
//! Both get the same messages, pages, reports, locks and answers over a vault
//! in memory each, made up here. After every step these must be equal, byte
//! for byte: the reply, what goes into the page, the question a call waits
//! with, the access as the app would keep it, whether anything changed, and
//! the whole vault with its pending saves. No reply, question to the user or
//! kept access may have a password in it.
//!
//! What is random in the core (ids) is handed to the Blood side, which asks its
//! host for it. A call of the Blood agent waits only for the user, a new
//! password and its proposal; so other calls come between at those places, on
//! both sides, and nowhere else.
pub mod book;
pub mod core;
pub mod drive;
pub mod gen;
pub mod oracle;
pub mod wire;

use std::cell::RefCell;

/// splitmix64
pub struct Rng(pub u64);

impl Rng {
    pub fn next(&mut self) -> u64 {
        self.0 = self.0.wrapping_add(0x9E3779B97F4A7C15);
        let mut z = self.0;
        z = (z ^ (z >> 30)).wrapping_mul(0xBF58476D1CE4E5B9);
        z = (z ^ (z >> 27)).wrapping_mul(0x94D049BB133111EB);
        z ^ (z >> 31)
    }
    pub fn below(&mut self, n: usize) -> usize {
        (self.next() % n.max(1) as u64) as usize
    }
    pub fn one_in(&mut self, n: usize) -> bool {
        self.below(n) == 0
    }
    pub fn of<T: Copy>(&mut self, from: &[T]) -> T {
        from[self.below(from.len())]
    }
}

/// Who gives the Blood agent its steps and answers for its core.
pub trait Host {
    fn call(&mut self, name: &str, args: &[&[u8]]) -> Vec<u8>;
}

thread_local! {
    static HOST: RefCell<Option<Box<dyn Host>>> = const { RefCell::new(None) };
    static ANSWER: RefCell<Vec<u8>> = const { RefCell::new(Vec::new()) };
}

/// # Safety
/// `p` is `n` bytes.
#[no_mangle]
pub unsafe extern "C" fn vh_agent_call(p: *const u8, n: u64) -> i64 {
    let request = if n == 0 { &[][..] } else { std::slice::from_raw_parts(p, n as usize) };
    let done = std::panic::catch_unwind(std::panic::AssertUnwindSafe(|| {
        let f = wire::read(request);
        HOST.with(|h| h.borrow_mut().as_mut().expect("a host").call(wire::text(f[0]), &f[1..]))
    }));
    let Ok(answer) = done else { std::process::abort() };
    let len = answer.len() as i64;
    ANSWER.with(|a| *a.borrow_mut() = answer);
    len
}

/// # Safety
/// `out` has `cap` bytes, room for the answer.
#[no_mangle]
pub unsafe extern "C" fn vh_agent_take(out: *mut u8, cap: u64) {
    ANSWER.with(|a| {
        let mut a = a.borrow_mut();
        assert!(a.len() as u64 <= cap);
        std::ptr::copy_nonoverlapping(a.as_ptr(), out, a.len());
        zeroize::Zeroize::zeroize(&mut *a);
    });
}

/// Runs the Blood agent on this thread until `host` says "stop"; the host back.
#[cfg(blood)]
pub fn run(host: Box<dyn Host>) -> Result<(), String> {
    extern "C" {
        fn vb_desk_run() -> i32;
        fn blood_last_trap_code() -> i32;
        fn blood_last_trap_msg() -> *const std::ffi::c_char;
    }
    HOST.with(|h| *h.borrow_mut() = Some(host));
    // SAFETY: as seam/helpers_agent_desk.h declares it.
    let went = unsafe { vb_desk_run() };
    let trap = unsafe { blood_last_trap_code() };
    HOST.with(|h| h.borrow_mut().take());
    if went == 1 && trap == 0 {
        return Ok(());
    }
    // SAFETY: a static or thread-local C string.
    let why = unsafe { std::ffi::CStr::from_ptr(blood_last_trap_msg()) };
    Err(format!("a trap, {trap}: {}", why.to_string_lossy()))
}

#[cfg(not(blood))]
pub fn run(_: Box<dyn Host>) -> Result<(), String> {
    Err("built without the Blood agent: use build.sh".into())
}

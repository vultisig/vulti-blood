//! Which branches and addresses depend on a secret, looked at while it runs:
//! the shares harness's check (harness/shares/src/bin/secrets.rs) on
//! blood/actlog. Run by tools/taint.py under valgrind.
//!   taint taint blood <operation> 0
//! The keys, and the passwords of the logins, are marked "undefined" for
//! memcheck, which then reports every branch on, and every address made
//! from, anything computed from them. Nothing here prints a secret.

use std::hint::black_box;
use va_actlog::gen::*;
use va_actlog::*;
use vulti_core::activity::BOX_SIZE;

/// A memcheck client request (valgrind.h, amd64); nothing when not under it.
#[cfg(target_arch = "x86_64")]
fn request(what: u64, p: *const u8, n: usize) {
    let args: [u64; 6] = [what, p as u64, n as u64, 0, 0, 0];
    let mut _r: u64 = 0;
    unsafe {
        std::arch::asm!(
            "rol rdi, 3", "rol rdi, 13", "rol rdi, 61", "rol rdi, 51", "xchg rbx, rbx",
            in("rax") args.as_ptr(), inout("rdx") _r, inout("rdi") 0u64 => _,
        );
    }
}
#[cfg(not(target_arch = "x86_64"))]
fn request(_: u64, _: *const u8, _: usize) {
    panic!("only written for x86-64");
}

const PASSWORD: &[u8] = b"correct horse battery";

/// VG_USERREQ__MAKE_MEM_UNDEFINED
fn secret(b: &[u8]) {
    request(0x4d43_0001, b.as_ptr(), b.len());
}

fn main() {
    let a: Vec<String> = std::env::args().collect();
    let op = a[3].as_str();
    let r = &mut Rng::for_case(3, 3);
    let mut b = b"VAB3".to_vec();
    b.extend(r.bytes(BOX_SIZE - 4));
    let pw = String::from_utf8(PASSWORD.to_vec()).unwrap();
    let held = logins(&[("bank.com".into(), "ann".into(), pw.clone()), ("shop.example".into(), "bob".into(), pw)]);
    let (key, to) = (r.bytes(32), r.bytes(1233));
    let mut e = event(r, 1 << 40);
    (e.kind, e.site) = ("get".into(), "bank.com".into());
    let list = entries(&[vulti_core::activity::record_entry(1, &[e.clone()], NOW)]);
    let row = rows(&[e]);
    let (held, key) = (black_box(held), black_box(key));
    held.windows(PASSWORD.len()).filter(|w| *w == PASSWORD).for_each(secret);
    secret(&key);
    let got = match op {
        "record" => blood::call(13, 0, 0, &b, &row, &held, &[]),
        "set_decoy" => blood::call(15, 0, 0, &b, &key, &to, &held),
        "keep_decoy" => blood::call(9, 1, NOW, &key, &list, &list, &[]),
        _ => panic!("record, set_decoy or keep_decoy"),
    };
    let ok = got.is_ok();
    request(0x4d43_0002, &ok as *const bool as *const u8, 1);
    println!("blood {op}: {}", if black_box(ok) { "ran" } else { "REFUSED" });
}

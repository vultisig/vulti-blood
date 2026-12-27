//! What a call leaves in memory: every writable page of the process is
//! searched, after the call, for the secrets it handled. The searched-for
//! bytes are kept masked and the caller's own buffers are zeroed first, so a
//! hit is a copy the library left. Registers are not looked at.
//!
//! It prints the counts (`--nocapture`). It asserts that the search sees a
//! planted copy, that nothing is found before a call, that the heap is clean
//! after one of Blood's, and the stack but for the software device key.
#![cfg(target_os = "linux")]

use vq_quick::*;
use vulti_core::quick::{DeviceKey, SoftwareDeviceKey};

extern "C" {
    fn vq_key(what: i64, b: *const u8, bl: usize, p: *const u8, pl: usize, o: *mut u8, ol: usize) -> i64;
    fn vq_key_generate(r: *const u8, rl: usize, o: *mut u8, ol: usize) -> i64;
    fn vq_call(
        op: i64, d: *const u8, dl: usize, s: *const u8, sl: usize, a: *const u8, al: usize,
        b: *const u8, bl: usize, c: *const u8, cl: usize, r: *const u8, rl: usize, o: *mut u8, ol: usize,
    ) -> i64;
}

/// While a measured call runs, a block that is freed stays as it was left: else the next block of its size may be laid over a copy
/// before anything looks, and which one that is changes with the compiler (0.0.25 hid the broken copy `label_moved` so).
/// Blood's own store of small blocks has to be off for that (BLOOD_RT_NOCACHE), which it reads at its first call and only while the
/// process has one thread: `EARLY` makes that call before `main`. `measure_here` asserts that it did.
mod kept {
    use std::ffi::c_void;
    use std::sync::atomic::{AtomicBool, AtomicUsize, Ordering::Relaxed};
    pub static ON: AtomicBool = AtomicBool::new(false);
    pub static SEEN: AtomicUsize = AtomicUsize::new(0);
    extern "C" {
        fn __libc_free(p: *mut c_void);
        fn __libc_realloc(p: *mut c_void, n: usize) -> *mut c_void;
        fn malloc(n: usize) -> *mut c_void;
        fn malloc_usable_size(p: *mut c_void) -> usize;
    }
    #[no_mangle]
    unsafe extern "C" fn free(p: *mut c_void) {
        if !ON.load(Relaxed) { __libc_free(p) } else { SEEN.fetch_add(1, Relaxed); }
    }
    #[no_mangle]
    unsafe extern "C" fn realloc(p: *mut c_void, n: usize) -> *mut c_void {
        if p.is_null() || n == 0 || !ON.load(Relaxed) { return __libc_realloc(p, n); }
        let new = malloc(n);
        if !new.is_null() { std::ptr::copy_nonoverlapping(p as *const u8, new as *mut u8, n.min(malloc_usable_size(p))); }
        new
    }
}

const MASK: u8 = 0xa5;

#[used]
#[link_section = ".init_array"]
static EARLY: extern "C" fn() = {
    extern "C" fn early() {
        // Any call that takes a block: a store made of nothing.
        let (key, none, count, random, mut o) = ([1u8; 32], [0u8; 1], [0u8; 8], [2u8; 4096], [0u8; 8192]);
        unsafe {
            vq_call(REBUILD, key.as_ptr(), 32, none.as_ptr(), 0, none.as_ptr(), 0, none.as_ptr(), 0, count.as_ptr(), 8, random.as_ptr(), 4096, o.as_mut_ptr(), 8192)
        };
    }
    early
};

/// A secret, masked. Each half of it is looked for, 14 bytes or more.
struct Needle {
    name: &'static str,
    masked: Vec<u8>,
}

fn mask(b: &[u8]) -> Vec<u8> {
    b.iter().map(|x| std::hint::black_box(x ^ MASK)).collect()
}

fn zero(b: &mut [u8]) {
    for x in b { unsafe { std::ptr::write_volatile(x, 0) } }
}

/// The dead stack below, overwritten.
#[inline(never)]
fn clear() {
    std::hint::black_box(&mut [0u8; 1 << 20]);
}

/// What was found of one needle: halves of it on this thread's stack and
/// elsewhere, and of every run of 8 bytes or more of it, wherever it lies,
/// the whole copies, the longest run, and which of its bytes there are in all.
#[derive(Clone, Default)]
struct Found {
    stack: usize,
    elsewhere: usize,
    whole: usize,
    longest: usize,
    seen: Vec<bool>,
}

impl Found {
    fn nothing(&self) -> bool {
        self.stack + self.elsewhere + self.longest == 0
    }
    fn bytes(&self) -> usize {
        self.seen.iter().filter(|x| **x).count()
    }
}

/// What of each needle is in writable memory. One pass over it all.
#[inline(never)]
fn count(needles: &[Needle]) -> Vec<Found> {
    let here = std::ptr::addr_of!(needles) as usize;
    let maps = std::fs::read_to_string("/proc/self/maps").unwrap();
    let mut found: Vec<Found> = needles.iter().map(|n| Found { seen: vec![false; n.masked.len()], ..Default::default() }).collect();
    // The needles, and where in each, that go on from a byte for 8 or more.
    let mut starts = vec![vec![]; 256];
    for (i, n) in needles.iter().enumerate() {
        for k in 0..=n.masked.len() - 8 { starts[usize::from(n.masked[k] ^ MASK)].push((i, k)); }
    }
    // Where the run of each needle that was last counted ends, so that none is counted twice.
    let mut ends = vec![0usize; needles.len()];
    for l in maps.lines() {
        let mut w = l.split_whitespace();
        let (range, perm) = (w.next().unwrap(), w.next().unwrap());
        if !perm.starts_with("rw") || l.contains("[v") { continue; }
        let (a, b) = range.split_once('-').unwrap();
        let (a, b) = (usize::from_str_radix(a, 16).unwrap(), usize::from_str_radix(b, 16).unwrap());
        for p in a..b {
            let at = |i: usize| unsafe { std::ptr::read_volatile((p + i) as *const u8) };
            for &(i, k) in &starts[usize::from(at(0))] {
                let all = &needles[i].masked;
                let n = (k..all.len()).take_while(|j| p + j - k < b && at(j - k) ^ MASK == all[*j]).count();
                let half = all.len() / 2;
                let f = &mut found[i];
                if k % half == 0 && n >= half && k + half <= all.len() {
                    if (a..b).contains(&here) { f.stack += 1 } else { f.elsewhere += 1 }
                }
                if n < 8 || p < ends[i] { continue; }
                ends[i] = p + n;
                f.whole += (n == all.len()) as usize;
                f.longest = f.longest.max(n);
                f.seen[k..k + n].fill(true);
            }
        }
    }
    found
}

/// `f` well below this frame, so that looking for what it left does not
/// write over it.
#[inline(never)]
fn deep(f: &dyn Fn()) {
    let below = std::hint::black_box([0u8; 1 << 16]);
    f();
    std::hint::black_box(&below);
}

/// Runs `call`, which zeroes the buffers it lends, once in this process if it
/// is the one asked for (VQ_WIPES_WHAT), and counts what is left.
fn after(what: &str, needles: &[Needle], call: impl Fn()) {
    if std::env::var("VQ_WIPES_WHAT").as_deref() != Ok(what) { return; }
    clear();
    // VQ_WIPES_COUNT: only the counts are wanted, of a build that leaves some.
    let counts_only = std::env::var_os("VQ_WIPES_COUNT").is_some();
    assert!(counts_only || count(needles).iter().all(Found::nothing), "{what}: something is found before the call");
    kept::ON.store(true, std::sync::atomic::Ordering::Relaxed);
    deep(&call);
    kept::ON.store(false, std::sync::atomic::Ordering::Relaxed);
    let found = count(needles);
    let line: String = needles.iter().zip(&found).map(|(n, f)| format!(" {}={}/{}", n.name, f.stack, f.elsewhere)).collect();
    let pieces: String = needles.iter().zip(&found).filter(|(_, f)| f.longest > 0)
        .map(|(n, f)| format!(" {}={}/{}/{} of {}", n.name, f.whole, f.longest, f.bytes(), f.seen.len())).collect();
    println!("{what} (halves, stack/elsewhere):{line}; (whole copies/longest run/bytes in all):{pieces}");
    if what.starts_with("blood") && !counts_only {
        assert!(found.iter().all(|f| f.elsewhere == 0), "{what}: a secret is left on the heap");
        // What the software key leaves (reports/crypto/quick.md) is counted only;
        // everything else is wiped, the shared x-coordinate by P-256's `ecdh`.
        for (n, f) in needles.iter().zip(&found) {
            assert!(f.stack == 0 || n.name.starts_with("device_key"), "{what}: {} is left on the stack", n.name);
        }
    }
}

const CALLS: &[&str] = &["blood generate", "blood ecdh", "blood get", "blood find_with_files", "blood passkeys", "blood upsert",
    "blood rebuild", "blood rebuild of many", "blood get of many", "blood upsert of many", "blood shared_item", "blood rebuild of files", "blood key_operations of files",
    "blood find_in_entries of files", "blood find_with_files of files", "rust ecdh", "rust get", "rust find_with_files", "rust upsert", "rust rebuild"];

/// a * 2^256 mod p: a field element in Montgomery form, little-endian bytes.
fn mont(a: &[u8; 32]) -> Vec<u8> {
    let p: [u64; 4] = [u64::MAX, 0xffff_ffff, 0, 0xffff_ffff_0000_0001];
    let mut x = [0u64; 4];
    for i in 0..4 { x[3 - i] = u64::from_be_bytes(a[8 * i..8 * i + 8].try_into().unwrap()); }
    for _ in 0..256 {
        let top = x[3] >> 63;
        for i in (1..4).rev() { x[i] = x[i] << 1 | x[i - 1] >> 63; }
        x[0] <<= 1;
        let (mut y, mut borrow) = (x, false);
        for i in 0..4 {
            let (d, b1) = y[i].overflowing_sub(p[i]);
            let (d, b2) = d.overflowing_sub(borrow.into());
            (y[i], borrow) = (d, b1 | b2);
        }
        if top == 1 || !borrow { x = y; }
    }
    x.iter().flat_map(|l| l.to_le_bytes()).collect()
}

fn reversed(b: &[u8]) -> Vec<u8> {
    b.iter().rev().copied().collect()
}

struct Set {
    key: Vec<u8>,
    needles: Vec<Needle>,
    entries: Vec<u8>,
    many: Vec<u8>,
    item: Vec<u8>,
    cred: Vec<u8>,
    random: Vec<u8>,
    files: Vec<u8>,
}

const H2C_DST: &[u8] = b"vulti/quick/v1/P256_XMD:SHA-256_SSWU_RO_";

/// Made on another thread, whose stack is gone when it ends.
fn set() -> Set {
    use p256::hash2curve::GroupDigest;
    let mut g = Gen(77);
    let key = g.key();
    let soft = SoftwareDeviceKey::from_bytes(key).unwrap();
    let point = p256::NistP256::hash_from_bytes(&[b"name:github"], &[H2C_DST]).unwrap();
    let z = soft.ecdh(&p256::PublicKey::from_affine(point.to_affine()).unwrap()).unwrap();
    let (_, host_key) = rust::host_slot(&soft, "github.com");
    let (_, name_key) = rust::blind_slot(&soft, b"name:github", H2C_DST, b"vulti/quick/tag/v1", b"vulti/quick/key/v1", OTHER).unwrap();
    let (prk, _) = hkdf::Hkdf::<sha2::Sha256>::extract(None, &z);
    let text = |g: &mut Gen| (0..28).map(|_| (b'a' + g.below(26) as u8) as char).collect::<String>();
    let (password, notes, file_key) = (text(&mut g), text(&mut g), text(&mut g));
    let private = g.bytes(32);
    let pk = vulti_core::passkey::Passkey {
        rp_id: "github.com".into(), credential_id: vec![1; 16], user_handle: vec![2], user_name: "jo".into(),
        user_display_name: String::new(), private_key: private.clone(), created_at: 1,
    };
    let login = vulti_core::vault::Entry {
        id: "a".into(), host: "github.com".into(), username: "jo".into(), password: password.clone(), notes: notes.clone(),
        quick: true, ..Default::default()
    };
    let mut with_key = login.clone();
    with_key.passkey = Some(pk.clone());
    let mut file = login.clone();
    (file.password, file.host) = (String::new(), String::new());
    file.file = Some(vulti_core::blob::FileRef { label: "github".into(), name: "f".into(), key: file_key.clone(), ..Default::default() });
    // Many logins of one site with a password short enough for Blood to keep it
    // in the value itself (up to 23 bytes): a list of them that grows or is
    // sorted moves them, and a move leaves the bytes behind.
    let short: String = (0..16).map(|_| (b'a' + g.below(26) as u8) as char).collect();
    // A store of their own: the three above are few enough to leave a key that
    // is not wiped where it can be found.
    let many: Vec<_> = (0..40).map(|i| vulti_core::vault::Entry {
        id: format!("s{i}"), host: "github.com".into(), username: format!("u{}", i * 7 % 40), password: short.clone(),
        updated_at: i % 5, quick: true, ..Default::default()
    }).collect();
    let many = make::packed(&many);
    // Files, of which a store keeps the label (as a row's name and, folded, as
    // the key of its slot) and the name. A label of one word goes the way of a
    // site's name, one of two words does not; one is too long to lie in the
    // value itself.
    let mut word = |n: usize| (0..n).map(|_| (b'a' + g.below(26) as u8) as char).collect::<String>();
    let (one, two, long, name) = (word(16), format!("{} {}", word(8), word(8)), format!("{} {}", word(15), word(16)), word(16));
    // A name with a block of its own: the allocator writes over the first 16 bytes of a block that is freed, so its tail is looked for.
    let name_long = word(48);
    let files: Vec<_> = (0..42).map(|i| vulti_core::vault::Entry {
        id: format!("f{i}"), quick: true,
        file: Some(vulti_core::blob::FileRef {
            label: [&one, &two, &long][i % 3].clone(), name: if i % 4 < 2 { name.clone() } else { name_long.clone() }, key: if i % 2 == 0 { short.clone() } else { String::new() }, ..Default::default()
        }), ..Default::default()
    }).collect();
    let files = make::packed(&files);
    let mut card = vulti_core::item::Item::default();
    card.kind = "card".into();
    card.title = (0..16).map(|_| (b'a' + g.below(26) as u8) as char).collect();
    card.fields.insert("number".into(), (0..16).map(|_| (b'0' + g.below(10) as u8) as char).collect());
    let item = serde_json::to_vec(&card).unwrap();
    let entries = make::packed(&[login, with_key, file]);
    let cred = serde_json::to_vec(&vulti_core::vault::Credential {
        username: "jo".into(), password: password.clone(), notes: notes.clone(), ..Default::default()
    }).unwrap();
    let needle = |name, b: &[u8]| Needle { name, masked: mask(b) };
    Set {
        needles: vec![
            needle("device_key", &key), needle("device_key_limbs", &reversed(&key)),
            needle("z", &z), needle("z_limbs", &reversed(&z)), needle("z_montgomery", &mont(&z)),
            needle("prk", &prk), needle("host_slot_key", &host_key), needle("name_slot_key", &name_key),
            needle("password", password.as_bytes()), needle("notes", notes.as_bytes()), needle("file_key", file_key.as_bytes()),
            needle("passkey", &private), needle("passkey_hex", hex::encode(&private).as_bytes()),
            needle("short_password", short.as_bytes()),
            needle("title", card.title.as_bytes()), needle("number", card.fields["number"].as_bytes()),
            needle("label_one", one.as_bytes()), needle("label_two", two.as_bytes()), needle("label_long", long.as_bytes()), needle("file_name", name.as_bytes()), needle("file_name_tail", name_long[16..].as_bytes()),
        ],
        files: mask(&files),
        key: mask(&key),
        entries: mask(&entries),
        many: mask(&many),
        item: mask(&item),
        cred: mask(&cred),
        random: g.bytes(8000),
    }
}

/// Buffers of the caller: filled from masked bytes, zeroed after.
fn lend(masked: &[u8], room: &mut [u8]) -> usize {
    for (r, m) in room.iter_mut().zip(masked) { unsafe { std::ptr::write_volatile(r, m ^ MASK) } }
    masked.len()
}

#[test]
fn what_is_left() {
    // The Rust heap of making the set is in this process: a child makes it.
    if std::env::var_os("VQ_WIPES_CHILD").is_none() {
        let me = std::env::current_exe().unwrap();
        let made = std::process::Command::new(&me).args(["--exact", "make_set", "--nocapture", "--ignored"]).env("VQ_WIPES_CHILD", "1").output().unwrap();
        assert!(made.status.success());
        let out = String::from_utf8(made.stdout).unwrap();
        let line = out.lines().find_map(|l| l.split("SET ").nth(1)).unwrap();
        let mut failed = Vec::new();
        for what in CALLS {
            let done = std::process::Command::new(&me).args(["--exact", "measure", "--nocapture", "--ignored"])
                .env("VQ_WIPES_CHILD", line).env("BLOOD_RT_NOCACHE", "1").env("VQ_WIPES_WHAT", what).output().unwrap();
            let out = String::from_utf8_lossy(&done.stdout);
            let said: Vec<&str> = out.lines().filter(|l| l.contains("halves, ")).collect();
            println!("{}", said.join("\n"));
            if !done.status.success() || said.len() != 1 { failed.push(*what); }
        }
        assert!(failed.is_empty(), "{failed:?}");
    }
}

/// Everything masked, so no secret is in the pipe or the environment as it is
/// (they are this test's own random bytes in any case).
#[test]
#[ignore = "run by what_is_left"]
fn make_set() {
    if std::env::var_os("VQ_WIPES_CHILD").is_none() { return; }
    let s = set();
    let mut parts = vec![hex::encode(&s.key), hex::encode(&s.entries), hex::encode(&s.many), hex::encode(&s.item), hex::encode(&s.cred), hex::encode(&s.random), hex::encode(&s.files)];
    for n in &s.needles { parts.push(format!("{}:{}", n.name, hex::encode(&n.masked))); }
    println!("\nSET {}", parts.join(","));
}

#[test]
#[ignore = "run by what_is_left"]
fn measure() {
    let Some(line) = std::env::var("VQ_WIPES_CHILD").ok().filter(|l| l.contains(',')) else { return };
    let line: &'static str = Box::leak(line.into_boxed_str());
    std::thread::Builder::new().stack_size(16 << 20).spawn(move || measure_here(line)).unwrap().join().unwrap();
}

fn measure_here(line: &'static str) {
    let mut w = line.split(',');
    let mut next = || hex::decode(w.next().unwrap()).unwrap();
    let (key, entries, many, item, cred, random, files) = (next(), next(), next(), next(), next(), next(), next());
    let needles: Vec<Needle> = w.map(|p| { let (n, h) = p.split_once(':').unwrap(); Needle { name: n, masked: hex::decode(h).unwrap() } }).collect();
    let mut k = [0u8; 32];
    let mut room = vec![0u8; 1 << 16];
    let mut out = vec![0u8; 1 << 16];
    let (kp, rp, op) = (k.as_mut_ptr() as usize, room.as_mut_ptr() as usize, out.as_mut_ptr() as usize);
    let k_of = || unsafe { std::slice::from_raw_parts_mut(kp as *mut u8, 32) };
    let room_of = || unsafe { std::slice::from_raw_parts_mut(rp as *mut u8, 1 << 16) };
    let out_of = || unsafe { std::slice::from_raw_parts_mut(op as *mut u8, 1 << 16) };

    // The search sees a planted copy.
    lend(&key, k_of());
    let seen = &count(&needles[..1])[0];
    assert!(seen.stack >= 2 && seen.whole >= 1 && seen.bytes() == 32, "a planted copy is not seen");
    zero(k_of());

    // One call of the module with this key, its buffers zeroed after. The
    // store comes back unmasked (it holds no secret in the clear).
    let call_with = |op_: i64, store: &[u8], a: &[u8], b: &[u8], c: &[u8], masked: &[u8], at_a: bool| -> Vec<u8> {
        lend(&key, k_of());
        let n = lend(masked, room_of());
        let (a, b) = if at_a { (&room_of()[..n], b) } else { (a, &room_of()[..n]) };
        let r = unsafe {
            vq_call(op_, k_of().as_ptr(), 32, store.as_ptr(), store.len(), a.as_ptr(), a.len(), b.as_ptr(), b.len(), c.as_ptr(), c.len(),
                random.as_ptr(), random.len(), op as *mut u8, 1 << 16)
        };
        assert!(r > 8, "code {r}");
        let got = if matches!(op_, REBUILD | UPSERT | PUT) { out_of()[8..r as usize].to_vec() } else { vec![] };
        zero(k_of());
        zero(room_of());
        zero(out_of());
        got
    };
    let call = |op_: i64, store: &[u8], a: &[u8], b: &[u8], masked: &[u8], at_a: bool| call_with(op_, store, a, b, &0u64.to_le_bytes(), masked, at_a);
    // Blood gives its blocks back at once: this call frees 98 blocks so, and 4 otherwise.
    kept::ON.store(true, std::sync::atomic::Ordering::Relaxed);
    let store = call(REBUILD, b"", b"", b"", &entries, true);
    kept::ON.store(false, std::sync::atomic::Ordering::Relaxed);
    let freed = kept::SEEN.load(std::sync::atomic::Ordering::Relaxed);
    assert!(freed > 50, "Blood keeps freed blocks for itself: {freed}");
    after("blood generate", &needles[..2], || {
        lend(&key, k_of());
        unsafe { vq_key_generate(k_of().as_ptr(), 32, op as *mut u8, 64) };
        zero(k_of());
        zero(out_of());
    });
    // The peer: the point every lookup of this name multiplies.
    use p256::elliptic_curve::sec1::ToSec1Point;
    use p256::hash2curve::GroupDigest;
    let point = p256::NistP256::hash_from_bytes(&[b"name:github"], &[H2C_DST]).unwrap();
    let peer = p256::PublicKey::from_affine(point.to_affine()).unwrap();
    let peer_bytes = peer.to_sec1_point(true).as_bytes().to_vec();
    after("blood ecdh", &needles[..5], || {
        lend(&key, k_of());
        unsafe { vq_key(4, k_of().as_ptr(), 32, peer_bytes.as_ptr(), 33, op as *mut u8, 64) };
        zero(k_of());
        zero(out_of());
    });
    let host = b"github.com";
    after("blood get", &needles, || { call(GET, &store, host, b"", b"", false); });
    after("blood find_with_files", &needles, || { call(FIND_WITH_FILES, &store, b"github", b"", b"", false); });
    after("blood passkeys", &needles, || { call(PASSKEYS, &store, host, b"", b"", false); });
    after("blood upsert", &needles, || { call(UPSERT, &store, host, b"", &cred, false); });
    after("blood rebuild", &needles, || { call(REBUILD, b"", b"", b"", &entries, true); });
    after("blood shared_item", &needles, || { call(SHARED_ITEM, b"", b"", b"", &item, true); });
    if std::env::var("VQ_WIPES_WHAT").is_ok_and(|w| w.ends_with("of many")) {
        after("blood rebuild of many", &needles, || { call(REBUILD, b"", b"", b"", &many, true); });
        let store = call(REBUILD, b"", b"", b"", &many, true);
        after("blood get of many", &needles, || { call(GET, &store, host, b"", b"", false); });
        after("blood upsert of many", &needles, || { call(UPSERT, &store, host, b"", &cred, false); });
    }

    if std::env::var("VQ_WIPES_WHAT").is_ok_and(|w| w.ends_with("of files")) {
        after("blood rebuild of files", &needles, || { call(REBUILD, b"", b"", b"", &files, true); });
        after("blood key_operations of files", &needles, || { call(KEY_OPERATIONS, b"", b"", b"", &files, true); });
        after("blood find_in_entries of files", &needles, || {
            let mut q = [0u8; 16];
            let n = lend(&needles.iter().find(|n| n.name == "label_one").unwrap().masked, &mut q);
            call_with(FIND_IN_ENTRIES, b"", b"", b"", &q[..n], &files, true);
            zero(&mut q);
        });
        let store = call(REBUILD, b"", b"", b"", &files, true);
        after("blood find_with_files of files", &needles, || {
            let label = &needles.iter().find(|n| n.name == "label_two").unwrap().masked;
            call(FIND_WITH_FILES, &store, b"", b"", label, true);
        });
    }

    // Rust, the module's own calls, for the key material (what it returns is
    // the caller's, so logins are not looked for).
    let parsed: vulti_core::quick::QuickStore = serde_json::from_slice(&store).unwrap();
    let soft = |f: &dyn Fn(&SoftwareDeviceKey)| {
        lend(&key, k_of());
        let d = SoftwareDeviceKey::from_bytes(*std::hint::black_box(&k_of().as_ref().try_into().unwrap())).unwrap();
        zero(k_of());
        f(&d);
    };
    after("rust ecdh", &needles[..5], || soft(&|d| { let mut z = d.ecdh(&peer).unwrap(); zero(&mut z); }));
    after("rust get", &needles[..8], || soft(&|d| { std::hint::black_box(parsed.get(d, "github.com").unwrap()); }));
    after("rust find_with_files", &needles[..8], || soft(&|d| { std::hint::black_box(parsed.find_with_files(d, "github").unwrap()); }));
    let zeros = [0u8; 4096];
    after("rust upsert", &needles[..8], || soft(&|d| {
        parsed.clone().upsert(d, "github.com", vulti_core::vault::Credential::default(), &mut rust::Stream::of(&zeros)).unwrap();
    }));
    let login = vulti_core::vault::Entry { host: "github.com".into(), password: "x".into(), quick: true, ..Default::default() };
    after("rust rebuild", &needles[..8], || soft(&|d| {
        std::hint::black_box(vulti_core::quick::QuickStore::rebuild(d, std::slice::from_ref(&login), 0, &mut rust::Stream::of(&zeros)).unwrap());
    }));
}

//! Cases for the Mac app's Blood library, each with what vulti-ffi answers:
//!
//!     vb-mac-cases <seed> <scale> [part ...] > cases        (blood-ffi/test.c reads them)
//!
//! Parts: slice, entries, files, items, folders, imports, key, codes, ssh, sessions, emergency, cosign, pictures, opening, pairing, slots, passkeys, quick, sharing, list, hold, log, reconcile, activity; none named: all.

mod activity;
mod codes;
mod common;
mod cosign;
mod emergency;
mod entries;
mod files;
mod folders;
mod imports;
mod items;
mod key;
mod list;
mod log;
mod opening;
mod pairing;
mod passkeys;
mod quick;
mod reconcile;
mod sessions;
mod sharing;
mod slice;
mod slots;
mod ssh;

use common::*;

fn main() {
    let args: Vec<String> = std::env::args().skip(1).collect();
    let number = |i: usize, d| args.get(i).map_or(d, |a| a.parse().expect("a number"));
    let (seed, scale): (u64, u64) = (number(0, 1), number(1, 1));
    let parts = &args[args.len().min(2)..];
    // The standard library's hash maps take a seed of their own, once.
    let _ = std::collections::HashMap::<u8, u8>::new();
    for (n, (name, cases)) in [("slice", slice::cases as fn(&mut Rng, u64)), ("entries", entries::cases), ("files", files::cases), ("items", items::cases), ("folders", folders::cases), ("imports", imports::cases), ("key", key::cases), ("codes", codes::cases), ("ssh", ssh::cases), ("sessions", sessions::cases), ("emergency", emergency::cases), ("cosign", cosign::cases), ("pictures", emergency::pictures), ("opening", opening::cases), ("pairing", pairing::cases), ("slots", slots::cases), ("passkeys", passkeys::cases), ("quick", quick::cases), ("sharing", sharing::cases), ("list", list::cases), ("hold", list::hold), ("log", log::cases), ("reconcile", reconcile::cases), ("activity", activity::cases)].into_iter().enumerate() {
        // `hold` asks an export of the tests' own (build.sh --with for-tests/list_hold): only when it is named.
        if parts.is_empty() && name == "hold" || !parts.is_empty() && !parts.iter().any(|p| p == name) { continue; }
        // Each part the same whatever else runs.
        GIVEN.lock().unwrap().0 = mix(seed + n as u64) >> 16;
        GIVEN.lock().unwrap().1.clear();
        cases(&mut Rng(mix(seed) ^ n as u64), scale);
    }
    // The C test asks for it: cases that stop short are no result.
    std::io::Write::write_all(&mut std::io::stdout(), &0u32.to_le_bytes()).unwrap();
}

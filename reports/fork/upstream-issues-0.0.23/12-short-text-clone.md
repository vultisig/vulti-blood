Title: [std] `std.text.zeroize` cannot reach the bytes a short `str` leaves behind when it is moved
Labels: enhancement

**Problem**
A `str` of up to 23 bytes can lie in the value itself, and a clone of an owned one always does, even when the original has a block of its own (`std.rt.str_clone_val`). Moving such a text, or a
record that holds it, copies the bytes and leaves the old ones where they were, for example in the block of a list whose records went to other lists. `std.text.zeroize` clears the text
where it is now, and the program has no handle on the old bytes any more. The docs of `zeroize` say that an inline string "wipes its 24-byte slot"; they do not say that earlier slots stay.

`lib.blood`:
```blood
namespace repro

struct Rec { text: str, n: u64 }

/// A copy of `s` in a block of its own.
fn own(s: str) -> str {
    let out = std.text.with_capacity(s.len() + 1)
    out.push(s)
    out
}

/// The text of `bytes`: 0 in a block of its own; 1 a clone of such a one; 2 made short, never cloned.
fn made(bytes: [u8], how: u64) -> str {
    let s = try { std.bytes.to_str(bytes)? } catch { _ => return "" }
    if how == 2 { return s }
    let one = own(s)
    std.text.zeroize(mut s)
    if how == 0 { return one }
    let copy = one.clone()
    std.text.zeroize(mut one)
    copy
}

/// Fills a list with 100 records, moves the odd ones to another list and the even ones to a third, then
/// gives every text there is to `zeroize`.
@export("keep")
pub fn keep(bytes: [u8], how: u64) -> u64 {
    let all: Vec<Rec> = Vec.with_capacity(100)
    for i in 0..100 { all.push(Rec { text: made(bytes, how), n: i }) }
    let odd: Vec<Rec> = Vec.with_capacity(100)
    let even: Vec<Rec> = Vec.with_capacity(100)
    for r in move all { if r.n % 2 == 1 { odd.push(r) } else { even.push(r) } }
    for r in mut odd { std.text.zeroize(mut r.text) }
    for r in mut even { std.text.zeroize(mut r.text) }
    odd.len() + even.len()
}
```
`package.blood`: `Package { name: "repro", version: "0.1.0", ffi: Ffi { symbols: ["keep"] } }`
```sh
blood build . --release --emit staticlib --emit-header h.h -o x.a
clang -O1 host.c x.a -lm -lpthread -ldl -o x
```
`host.c` calls `keep` with a text of 16 letters, clears its own buffer, then reads all writable memory of the process but the stack (`/proc/self/maps`) and counts the text. One run each:

| `how` | copies left |
|---|---:|
| 0: a block of its own | 0 |
| 1: a clone of one that has a block of its own | 99 |
| 2: made short, never cloned | 99 |

The same on 0.0.23 (f3fc22cb) and dev f80a1fe2, with the built-in libLLVM and with `BLOOD_RELEASE_CC=clang` (clang 18), Linux x86_64.

**Proposed behavior**
- The docs of `std.text.zeroize` say it: it does not reach where a short text was before it was moved, and a clone of up to 23 bytes is always such a text.
- They name the way round it, or std gets a function for it: a text made with `std.text.with_capacity(n + 1)` and `push` has a block of its own, so a move carries the address alone.

**Alternatives**
`Secret<Vec<u8>>`, whose bytes are never in the value. It is `linear`, so records that hold one cannot be cloned or dropped like others.

Related: #8579.

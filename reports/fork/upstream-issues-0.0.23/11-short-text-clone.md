Title: `std.text.zeroize` cannot reach a short text that was cloned and then moved
Labels: enhancement

**Problem**
A `str` of up to 23 bytes that is cloned lies in the value itself, also when the original has a block of its own (`std.rt.str_clone_val`). A move copies those bytes and leaves the old
ones: when a `Vec` grows, when an element is taken out, when a list is sorted. `std.text.zeroize` on the text where it is now does not reach them, and nothing else can.

In the program below 100 records are pushed to a `Vec`, then every text in it is given to `zeroize`. With `one.clone()` 63 copies of the text are left in memory that was freed. With a text
made in a block of its own (`std.text.with_capacity(n + 1)`, then `push`) there are none.
```blood
struct Rec { text: str, n: u64 }

@export("keep")
pub fn keep(bytes: [u8]) -> u64 {
    let s = try { std.bytes.to_str(bytes)? } catch { _ => return 0 }
    let list: Vec<Rec> = []
    for i in 0..100 {
        let one = Rec { text: own(s), n: i }    // own: with_capacity, push
        list.push(one.clone())
        std.text.zeroize(mut one.text)
    }
    for r in mut list { std.text.zeroize(mut r.text) }
    list.len()
}
```
Seen on 0.0.23 (f3fc22cb) and dev f80a1fe2, Linux x86_64, `--release --emit staticlib`, built-in libLLVM and clang 18 alike; memory counted by the C host, off the stack.

**Proposed behavior**
One of these, the first being the smallest:
- The docs of `std.text.zeroize` say it: it clears the text where it is, not where it was moved from, and a short text is moved with its bytes; a clone of any text of up to 23 bytes is such a text.
- A way to copy a text into a block of its own (`std.text.clone_boxed(s)`), so that moves carry the address alone.
- A clone of a text that has a block of its own gets one too.

**Alternatives**
`Secret<Vec<u8>>`, whose bytes are never in the value; it is `linear`, so records that hold one cannot be cloned or kept in the usual lists. Copying each field by hand, which nothing checks: `.clone()` cannot be
given another meaning for a type, nor forbidden for it without forbidding `match` and `for` too.

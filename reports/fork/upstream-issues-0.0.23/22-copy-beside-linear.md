Title: [own] a refutable pattern that takes a `linear` value out of a nested payload deep-copies its owned siblings
Labels: bug, performance

**Problem**
`let .Some((lease, r)) = take()` copies `r`, a `Vec`, whole, when `lease` is `linear`: about 0.3 ms for 4 MB on each call. Taken apart in two steps, `let .Some(got) = …` and `let (lease, r) = move got`, nothing is copied. The source is a temporary that nobody can use afterwards, so there is nothing to keep, and nothing in the program says that a copy is made.

It is the same with `match` and `if … is`, with `Result`, with `move x` as the source, and with a struct in the place of the tuple. If the sibling is itself a `linear struct` that owns a `Vec`, that `Vec` is copied as well, though such a value is meant to exist once.
Not copied: the same patterns without a `linear` value among the siblings; a payload with no tuple or struct inside the variant (`.Two(lease, r)`); `let (lease, r) = f()`; `let (lease, r) = f() ?? return …`.

`std.hot.try_box_lease` hands out exactly this shape, `(BoxLease<T>, T)`, so a function that returns it in an `Option` copies the boxed value at every look.

0.0.22, 0.0.27 (635fdfc3) and `dev` (bcd86f0af) do this.

**Reproduce**
`blood build main --release -o main && ./main`, Linux x86-64:

| | nested | apart |
|---|--:|--:|
| 0.0.22 | 301,226 ns | 4 ns |
| 0.0.27 | 305,366 ns | 2 ns |
| dev bcd86f0af | 282,248 ns | 1 ns |

```blood
linear struct Lease { id: u64 }

@inline(never)
fn take(move q: Vec<u8>) -> Option<(Lease, Vec<u8>)> {
    if q.len() == 0 { .None } else { .Some((Lease { id: 1 }, move q)) }
}

@inline(never)
fn give(move lease: Lease, move q: Vec<u8>) -> Vec<u8> { let Lease { .. } = move lease; q }

fn nested(move q: Vec<u8>) -> Vec<u8> {
    let .Some((lease, r)) = take(move q) else { return [] }
    give(move lease, move r)
}

fn apart(move q: Vec<u8>) -> Vec<u8> {
    let .Some(got) = take(move q) else { return [] }
    let (lease, r) = move got
    give(move lease, move r)
}

fn main() needs { std.sys.Stdio, std.sys.Clock } {
    let q: Vec<u8> = []
    for i in 0u64..4_000_000 { q.push(7) }
    let t = std.time.Timer.start()
    for i in 0u64..200 { q = nested(move q) }
    std.sys.Stdio.eprintln("nested ${std.time.Timer.elapsed_ns(t) / 200} ns")
    t = std.time.Timer.start()
    for i in 0u64..200 { q = apart(move q) }
    std.sys.Stdio.eprintln("apart ${std.time.Timer.elapsed_ns(t) / 200} ns")
}
```

**Proposed behavior**
A binding taken out of an owned temporary, or out of `move x`, moves, whatever its siblings are. Where that cannot be done, a diagnostic, as an implicit copy of a large owner is hard to see.

**Alternatives**
The two steps above, which is what we do.

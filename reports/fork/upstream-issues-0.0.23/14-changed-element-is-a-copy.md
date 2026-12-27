Title: [compiler] Changing `let row = rows[0]` changes a silent copy; the same through `for` is refused
Labels: bug, compiler

**Version**
`blood 0.0.25` (427981f4), built from source on Linux. 0.0.22 and 0.0.23 do the same.

**Platform**
Linux x86_64 (Ubuntu 24.04)

**Minimal reproduction**
```blood
namespace repro

test "a change through a bound element" {
    let rows: Vec<Vec<u8>> = [[1]]
    let row = rows[0]
    row.push(2)
    assert rows[0].len() == 2
}
```

**Command**
```sh
blood test
```

**Expected vs actual**
- Expected: `row.push(2)` is refused, or `let row = rows[0]` asks for `.clone()`. `docs/guide/ownership.md` says that `v[i]` is a "view until last use, never an owner" and that one copies with `.clone()`.
- Actual: it compiles, and `row` is a copy of its own, so the change is lost:
```
fail cases=1: blood failure: assert failed in repro:repro.a change through a bound element (repro.blood:7)
1 != 2
```

`blood check` and `blood lint` say nothing. The same element from a loop, `for row in rows { row.push(2) }`, is refused (`cannot_mutate_immutable_borrow`), and so is `let x = row` in it followed by a change of `x`.
`rows[0].push(2)` works as written.

It is easy to miss where the change is all there is to see, as with `row.clear()`, or `std.text.zeroize(mut row)` on a `Vec<str>`: the program goes on with the element as it was.
A refusal, or a lint that names the copy, would show it.

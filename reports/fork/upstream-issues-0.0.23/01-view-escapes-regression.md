Title: [compiler] `view_escapes` refuses a match on an indexed view inside a loop; 0.0.22 accepts it
Labels: bug, compiler

**Version**
`blood 0.0.23` (tag v0.0.23, f3fc22cb) and dev at 76481469, both built from source on Linux. 0.0.22 accepts the program.

**Platform**
Linux x86_64 (Ubuntu 24.04)

**Minimal reproduction**
```blood
namespace repro

struct Doc { src: [u8] }

@derive(Copy)
struct Node { doc: view Doc, at: u64 }

struct Cursor { at: u64 }

fn Cursor.next(mut c: Cursor, v: Node) -> Option<Node> from { v } {
    if c.at == 4 { return .None }
    c.at = c.at + 1
    .Some(Node { doc: v.doc, at: c.at })
}

fn parts(v: Node) -> Vec<Option<Node>> from { v } {
    let out: Vec<Option<Node>> = [.None]
    let c = Cursor { at: 0 }
    while c.next(v) is .Some(n) { out[0] = .Some(n) }
    out
}

fn count(x: Node) -> u64 { parts(x).len() }

fn total(root: Node) -> u64 {
    let sum: u64 = 0
    let c = Cursor { at: 0 }
    while c.next(root) is .Some(e) {
        let m = parts(e)
        sum = sum + match m[0] { .Some(p) => count(p), .None => 0 }
    }
    sum
}
```

**Command**
```sh
blood check .
```

**Expected vs actual**
- Expected: accepted, as by 0.0.22. `count` returns a `u64`, so nothing borrowed outlives the match.
- Actual, on 0.0.23 and dev alike:
```
[access] rejected view_escapes: borrowed view (borrowed at expr 24) (repro:repro.total) at lib.blood:30:46 (expr 24)
  --> lib.blood:30:46
   |
30 |         sum = sum + match m[0] { .Some(p) => count(p), .None => 0 }
 at lib.blood:30:46 (expr 24): `root` borrows `p` here
  --> lib.blood:30:46
   |
30 |         sum = sum + match m[0] { .Some(p) => count(p), .None => 0 }
  hint: `root` holds a view of local `p` past its scope: write `.clone()` where the view is kept (a local cannot escape via `from`), or `move` `p` if it is owned, or declare `from {}` on the service or trait op when its result owns what it returns
error: 1 definition(s) refused
```

Any one of these makes it accepted: `Doc { src: Vec<u8> }` in place of `[u8]`; the match outside the loop; the loop body in a function of its own.
It starts with 5f749a02 (#868, for #789): a compiler built from its parent accepts this program, one built from the commit refuses it. 6807d242 (#5236) took back the
call-returned case and kept indexed places; here the match is on `m[0]`. It is still refused at v0.0.23 and on dev at 76481469.

**Kind**
- Rejected code that should be accepted, or a misleading diagnostic

(A comment for issue 789, in place of 01-view-escapes-regression.md. Choose one, not both.)

The change for this issue has a side effect: code that 0.0.22 accepts is refused with `view_escapes` since. The program below returns nothing borrowed;
`count` gives a `u64`. 0.0.22 accepts it; 0.0.23 (f3fc22cb) and dev at 76481469 refuse it, on Linux x86_64. 
It starts with 5f749a02 (#868): its parent accepts the program, the commit refuses it, and 6807d242 (#5236) did not take that part back.
`Doc { src: Vec<u8> }` in place of `[u8]`, or the loop body in its own function, makes it accepted.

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
```
[access] rejected view_escapes: borrowed view (borrowed at expr 24) (repro:repro.total) at lib.blood:30:46 (expr 24)
  --> lib.blood:30:46
   |
30 |         sum = sum + match m[0] { .Some(p) => count(p), .None => 0 }
 at lib.blood:30:46 (expr 24): `root` borrows `p` here
```

The two shapes upstream's open issue 789 names, against draft 01 (`blood check`, a fresh cache each):

| | 0.0.22 | 0.0.23 | dev 20de4302 and 76481469 |
|---|---|---|---|
| `indexed.blood`: view of a payload matched on an element of a `Vec` | refused | accepted | accepted |
| `call.blood`: the view comes from a called function | refused | refused | refused |
| `../view-escapes` (draft 01) | accepted | refused | refused |

So 01 is another fault: code that 0.0.22 took is refused since. Whether the change made for 789 (5f749a02) causes it is being tested by building the compiler
before and at that commit.

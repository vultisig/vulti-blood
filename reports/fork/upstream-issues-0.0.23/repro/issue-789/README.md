The two shapes upstream's open issue 789 names, against draft 01 (`blood check`, a fresh cache each):

| | 0.0.22 | 0.0.23 | dev 20de4302 and 76481469 |
|---|---|---|---|
| `indexed.blood`: view of a payload matched on an element of a `Vec` | refused | accepted | accepted |
| `call.blood`: the view comes from a called function | refused | refused | refused |
| `../view-escapes` (draft 01) | accepted | refused | refused |

So 01 is another fault: code that 0.0.22 took is refused since. The change made for 789 causes it. Two compilers built from upstream's history, `--dev`, with 0.0.22:

| | parent of 5f749a02 (2c387521) | 5f749a02 (#868) |
|---|---|---|
| `indexed.blood` | refused | accepted |
| `call.blood` | refused | accepted; refused again since 6807d242 |
| draft 01 | **accepted** | **refused** |

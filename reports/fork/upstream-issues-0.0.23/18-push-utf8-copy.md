Title: [std] `std.text.push_utf8` copies a text of more than 46 bytes once more, and frees the copy as it is
Labels: bug, performance

**Problem**
`push_utf8` appends up to 46 bytes without an allocation. From 47 on it does `s.push(raw_str_view(bytes))`, which makes an owned text, copies out of it and frees it. So an append into a text that has the room allocates and copies twice, and where the bytes are a password or a key they stay in the freed block, out of the caller's reach: `std.text.zeroize(mut s)` cannot get at it. Into an empty text without room the copy becomes the text's own block, and nothing is left. Seen on 0.0.23 and 0.0.25 (427981f4); dev reads the same (08cf1146).

**Reproduce**
```blood
let s = std.text.with_capacity(65)
std.text.push_utf8(mut s, b[0..n])?
std.text.zeroize(mut s)
```
A `malloc` and `free` that count, with `BLOOD_RT_NOCACHE=1`, `--release`, Linux x86-64:

| n | blocks | what lies in them when they are freed |
|---|---|---|
| 46 | the text's own | nothing |
| 47 | the text's own, and one of 64 bytes | in the second all 47 bytes |

**Proposed behavior**
No block but the text's own: the bytes are validated already, so they can be appended where they are, as `push_utf8_sso_chunks` does for the short ones.

**Alternatives**
- Appending in pieces of at most 46 bytes, cut between characters. We do that outside of std now.
- Keeping it, with a line in its documentation that a copy is freed.

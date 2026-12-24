# `std.json.Doc` frees an unwiped copy of every string with an escape

Draft of a bug report for Blood. Not sent.

**Version:** blood 0.0.22 (#609f4152), macOS on Apple silicon, `--release`.

## What happens

`Doc` borrows its input, but a string with an escape in it (`\n`, `\"`, `\u0041`)
is unescaped into the private field `unesc: std.bytes.Bytes`. When the `Doc` is
dropped that block goes back to the allocator as it is. The field is private and
`Doc` has no `zeroize`, so a program that reads a password, a private key (each
PEM key has `\n` in it) or a token from JSON cannot remove the copy, however
carefully it wipes its own.

A program can wipe everything else: `Bytes.zeroize`, `std.text.zeroize` and
`Vec.zeroize` exist and work.

## Reproducer

`package.blood`

```
Package {
    name: "r"
    version: "0.1.0"
    ffi: Ffi { symbols: ["read_one"] }
}
```

`r.blood`

```
namespace r

@export("read_one")
pub fn read_one(json: [u8]) -> i32 {
    let doc = try { std.json.Doc.parse_bytes(json)? } catch { std.json.Bad { .. } => return -1 }
    match doc.root().as_str_bytes() { .Some(b) => b.len().to_i32(), .None => -1 }
}
```

`r.c`

```c
// Counts the places in writable memory that hold the text after the call.
#include <mach/mach.h>
#include <mach/mach_vm.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
int32_t read_one(const uint8_t *json, size_t len);
static volatile char text[33], in[64];
int main(void) {
    for (int i = 0; i < 32; i++) text[i] = 'A' + (i * 7) % 26;      // made here, so no constant matches
    int plain = 0;
    for (int with_escape = 0; with_escape < 2; with_escape++) {
        int n = 0;
        in[n++] = '"';
        for (int i = 0; i < 32; i++) in[n++] = text[i];
        if (with_escape) { in[n++] = '\\'; in[n++] = 'n'; }
        in[n++] = '"';
        int r = read_one((const uint8_t *)in, n);
        memset((void *)in, 0, sizeof in);
        int found = -1;                                             // `text` itself
        mach_vm_address_t at = 0; mach_vm_size_t size; natural_t depth = 0;
        for (;; at += size) {
            struct vm_region_submap_info_64 info; mach_msg_type_number_t c = VM_REGION_SUBMAP_INFO_COUNT_64;
            if (mach_vm_region_recurse(mach_task_self(), &at, &size, &depth, (vm_region_recurse_info_t)&info, &c)) break;
            if (info.is_submap) { depth++; size = 0; continue; }
            if ((info.protection & 3) != 3 || info.user_tag == VM_MEMORY_STACK) continue;
            for (char *p = (char *)at, *end = p + size; (p = memmem(p, end - p, (char *)text, 32)); p++) found++;
        }
        printf("%s escape: length %d, copies left %d\n", with_escape ? "with an" : "without an", r, found);
    }
}
```

```
blood build r --release --emit cdylib -o "$PWD/libr.dylib"
cc -O1 r.c -L. -lr -Wl,-rpath,"$PWD" -o r && ./r
```

prints

```
without an escape: length 32, copies left 0
with an escape: length 33, copies left 1
```

Expected: a way to get 0 in both. (A `malloc`/`free` hook does not show this, as
Blood has its own allocator; the program looks at the memory itself.)

## What would fix it

Either is enough; the second also saves the copy.

1. **A `Doc` that wipes.** `Doc.zeroize(mut d)`, over the full capacity of
   `unesc` and of `src_buf` (`parse_into` and `parse_bytes_into` copy the whole
   input there). It must also reach the blocks these outgrew: either reserve
   once (the unescaped text is never longer than the input) or wipe the old
   block when growing. `ParseOptions { secret: true }`, doing so on drop, would
   be harder to forget.
2. **An accessor that does not unescape in the `Doc`.** Keep the string's span
   and whether it has an escape, and offer:
   - `DocNode.str_span(n) -> Option<StringSpan>`, borrowed from the source;
   - `DocNode.read_str_into(n, mut out: std.bytes.Bytes) -> bool`, which
     unescapes into the caller's buffer and never grows it past one reservation;
   - `DocNode.str_eq(n, want: [u8]) -> bool`, comparing without a copy (as
     `DocField.key_eq` is used for names).

`std.json.Pull` with a caller's `scratch` already works this way and leaves
nothing. It does not serve where a document has to be read out of order.

A sentence in the documentation of `Doc` until then ("keeps decoded copies of
strings with escapes; not for secrets") would have saved us the leak.

## Near it

`std.text.push_utf8` and `from_utf8_slice` have the same fault on another path:
over 46 bytes they go through a copy that is freed unwiped.

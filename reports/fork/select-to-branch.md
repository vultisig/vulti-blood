# A choice written with masks, compiled to a branch (x86-64, 2026-12-25)

Blood 0.0.22, `--release`, Linux x86-64, both the default build (x86-64-v3)
and `BLOOD_CPU=-march=x86-64`. Found while making `blood/p384` faster
(reports/crypto/p384.md, "Speed against Rust", step 2). Not reported
upstream (no contact with upstream Blood).

**What.** The end of `invert` in `blood/p384/mont.blood` chose between d and
its negation by a mask:

```
let r = csel(sign_mask(f[6]), mneg(d, md), d)
```

`csel` is `(a & mask) | (b & ~mask)` limb by limb. In both x86-64 builds
the optimiser computed `mneg(d)` into registers and then branched on the
sign of f, reloading d from the stack when it was positive:

```
106a:  test rdi,rdi
106d:  js   1099          ; f < 0: keep -d in registers
106f:  mov  rsi,[rbp-0x180]   ; else six loads of d
...
```

The sign of f at the end depends on the number inverted, a secret (a key, a
nonce). The two paths differ by six loads. harness/ct's static listing
showed the branch as one more conditional branch than the loop counter.

**Fix (in the source, kept).** The bit is made opaque first:
`csel(mask_of((f[6] >> 63).black_box()), mneg(d, md), d)`. After it,
`invert_p` and `invert_n` have one conditional branch each, the loop
counter, in both builds. The same remedy as `lt` (p256.md).

**Minimal case: not reproduced.** `select-to-branch/` here is the
same choice alone in a function (six limbs, a negation mod p, the mask from
the top bit of an argument): it compiles to `andn`/`vpand`, no branch, in
both builds. The branch needs the surrounding function (the 15 rounds,
values spilled to the stack); a smaller case that keeps it was not found.
So the rule stays: read the machine code of every build after every change;
an inlined mask is not a promise.

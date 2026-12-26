Title: An attribute that clears a function's stack frame and registers when it returns
Labels: enhancement

**Problem**
`Secret<T>` wipes its own storage, but copies the compiler makes stay: spills, moved-from values and caller-saved registers. The docs of `std.crypto.Secret` name this ("scalar
register spills remain controlled by codegen"). Source code cannot reach those copies. #6531 is a concrete case: it reports key words left in a stack spill slot of the release build after `std.hash.blake3_keyed` returns.

**Proposed behavior**
A function attribute, for example `@scrub`, under which the function clears the stack it used and the caller-saved registers before it returns, apart from its result. A
marked function that calls an unmarked one could give a warning. Not in 0.0.23 (f3fc22cb) or dev f80a1fe2: the attribute is refused, as any made-up name is.

**Alternatives**
A helper that overwrites the stack below the caller. It guesses the size and does not reach registers. LLVM's `zero-call-used-regs` covers the registers alone.
An implementation, tested on Linux x86_64 only, is commit 0621adbc on https://github.com/vultisig/blood/tree/vulti/all-0.0.23.

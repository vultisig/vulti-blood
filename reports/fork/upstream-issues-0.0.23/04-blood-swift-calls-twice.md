Title: blood-swift: a string or bytes result calls the export twice; allow a one-call shape
Labels: enhancement

**Problem**
For every `string` or `bytes` result the generated wrapper calls the export once with no buffer to learn the length, then again to fill it. The README says read-only
queries are retry-safe. A function that is not one, such as one that draws random bytes or takes an item from a queue, runs its effect twice, and if
the second answer is longer the call throws `protocolViolation`. Nothing in the schema or the output warns of it. The buffer is also not cleared
before it is released, which matters when the result is sensitive.

Seen with `tools/blood-swift` at v0.0.23 (f3fc22cb) and dev 20de4302. For `fn token(seed u64) -> string throws ReproError as rp_token` it writes:
```swift
public func token(_ seed: UInt64) throws -> String {
    var __bloodNeeded: UInt64 = 0
    try bloodStatus { __bloodErr in
        CRepro.rp_token(seed, nil, 0, &__bloodNeeded, __bloodErr, bloodErrorCapacity)
    }
    if __bloodNeeded == 0 { return "" }
    let __bloodCount = try bloodCheckedCapacity(__bloodNeeded, "rp_token")
    return try withUnsafeTemporaryAllocation(of: UInt8.self, capacity: __bloodCount) { __bloodOut in
        var __bloodWritten: UInt64 = 0
        try bloodStatus { __bloodErr in
            CRepro.rp_token(seed, __bloodOut.baseAddress, __bloodOut.count, &__bloodWritten, __bloodErr, bloodErrorCapacity)
        }
        if __bloodWritten > UInt64(__bloodOut.count) {
            throw ReproError.protocolViolation("rp_token: wrote \(__bloodWritten) into \(__bloodOut.count) bytes")
        }
        return try bloodDecodeUTF8(__bloodOut.baseAddress!, Int(__bloodWritten), "rp_token")
    }
}
```

**Proposed behavior**
- A mark in the schema, for example `once`, for functions that must run one time: the wrapper passes a buffer at the first call (a size given in the schema, or a
  default) and the export must refuse, before any effect, when it is too small.
- Clear the temporary buffer after the result is copied out.

**Alternatives**
Keeping the first answer behind a handle and reading it with a second export. It works, but each such function needs three exports.

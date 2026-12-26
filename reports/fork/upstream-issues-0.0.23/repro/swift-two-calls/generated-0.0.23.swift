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

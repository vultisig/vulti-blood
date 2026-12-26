#!/bin/sh
VULTI_FFI_SWIFT=/private/tmp/claude-501/s/599319929471/scratchpad/mac3/a2/../first/uniffi.swift sh /Users/dev/Dev/Vulti/vulti-blood/mac/swift/generate.sh && cp /Users/dev/Dev/Vulti/vulti-blood/mac/swift/DropIn/vulti_ffi.swift /Users/dev/Dev/Vulti/worktrees/mac/first-mac-build-a2/bindings/swift/vulti_ffi.swift && git -C /Users/dev/Dev/Vulti/vulti-blood diff --stat

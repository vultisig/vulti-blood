// FOR THE EMULATOR ALONE, never in an app: room for what f16.py puts in the place of arm64's conversions between f32 and f16. An x86-64
// emulator without hardware help has a CPU without F16C, and its translator of arm64 code gives up at such a conversion.
#if defined(__aarch64__)
    .section .text.vulti_f16,"axR",%progbits     // R: kept though nothing calls it; f16.py finds both by the words in front
    .balign 16
    .ascii "vulti f16 common"
    .type vulti_f16_common, %function
// w0: kind | to << 8 | from << 16. x0 and x30 are kept by who comes here; all else by this.
vulti_f16_common:
    sub sp, sp, #720
    stp q0, q1, [sp, #176]
    stp q2, q3, [sp, #208]
    stp q4, q5, [sp, #240]
    stp q6, q7, [sp, #272]
    stp q8, q9, [sp, #304]
    stp q10, q11, [sp, #336]
    stp q12, q13, [sp, #368]
    stp q14, q15, [sp, #400]
    stp q16, q17, [sp, #432]
    stp q18, q19, [sp, #464]
    stp q20, q21, [sp, #496]
    stp q22, q23, [sp, #528]
    stp q24, q25, [sp, #560]
    stp q26, q27, [sp, #592]
    stp q28, q29, [sp, #624]
    stp q30, q31, [sp, #656]
    stp x1, x2, [sp, #0]
    stp x3, x4, [sp, #16]
    stp x5, x6, [sp, #32]
    stp x7, x8, [sp, #48]
    stp x9, x10, [sp, #64]
    stp x11, x12, [sp, #80]
    stp x13, x14, [sp, #96]
    stp x15, x16, [sp, #112]
    stp x17, x18, [sp, #128]
    stp x29, x30, [sp, #144]
    mrs x1, nzcv
    str x1, [sp, #160]
    add x1, sp, #176
    bl vulti_f16_convert
    ldr x1, [sp, #160]
    msr nzcv, x1
    ldp x29, x30, [sp, #144]
    ldp x17, x18, [sp, #128]
    ldp x15, x16, [sp, #112]
    ldp x13, x14, [sp, #96]
    ldp x11, x12, [sp, #80]
    ldp x9, x10, [sp, #64]
    ldp x7, x8, [sp, #48]
    ldp x5, x6, [sp, #32]
    ldp x3, x4, [sp, #16]
    ldp x1, x2, [sp, #0]
    ldp q0, q1, [sp, #176]
    ldp q2, q3, [sp, #208]
    ldp q4, q5, [sp, #240]
    ldp q6, q7, [sp, #272]
    ldp q8, q9, [sp, #304]
    ldp q10, q11, [sp, #336]
    ldp q12, q13, [sp, #368]
    ldp q14, q15, [sp, #400]
    ldp q16, q17, [sp, #432]
    ldp q18, q19, [sp, #464]
    ldp q20, q21, [sp, #496]
    ldp q22, q23, [sp, #528]
    ldp q24, q25, [sp, #560]
    ldp q26, q27, [sp, #592]
    ldp q28, q29, [sp, #624]
    ldp q30, q31, [sp, #656]
    add sp, sp, #720
    ret
    .balign 16
    .ascii "vulti f16 room.."
vulti_f16_room: .space 16384
#endif
    .section .note.GNU-stack,"",%progbits

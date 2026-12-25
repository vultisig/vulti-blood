 .globl cap
cap: push %rbx; push %rbp; mov %rsp,%rbp; mov %rdi,%rbx; and $-64,%rsp
 mov 0(%rbx),%rdi; mov 8(%rbx),%rsi; mov 16(%rbx),%rdx; mov 24(%rbx),%rcx; mov 32(%rbx),%r8; mov 40(%rbx),%r9
 call *48(%rbx)
 lea regs(%rip),%rbx
 mov %rax,0(%rbx); mov %rcx,8(%rbx); mov %rdx,16(%rbx); mov %rsi,24(%rbx); mov %rdi,32(%rbx); mov %r8,40(%rbx); mov %r9,48(%rbx); mov %r10,56(%rbx); mov %r11,64(%rbx)
 .irp r,0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25,26,27,28,29,30,31
 vmovdqu64 %zmm\r,128+64*\r(%rbx)
 .endr
 .irp r,0,1,2,3,4,5,6,7
 kmovq %k\r,72+8*\r-8(%rbx)
 .endr
 mov 0(%rbx),%rax; mov %rbp,%rsp; pop %rbp; pop %rbx; ret
 .bss
 .balign 64
 .globl regs
regs: .skip 4096
 .section .note.GNU-stack,"",@progbits

; Which calls survive `opt -passes='default<O3>' -S volatile-memset.ll`?
; Each helper only zeroes its own stack slot, with a volatile operation.
target triple = "x86_64-unknown-linux-gnu"
define internal void @by_memset() noinline nounwind {
  %b = alloca [4096 x i8]
  call void @llvm.memset.p0.i64(ptr %b, i8 0, i64 4096, i1 true)
  ret void
}
define internal void @by_store() noinline nounwind {
  %b = alloca i64
  store volatile i64 0, ptr %b
  ret void
}
; The candidate fix: an empty side-effecting asm that is handed the pointer.
define internal void @by_memset_barrier() noinline nounwind {
  %b = alloca [4096 x i8]
  call void @llvm.memset.p0.i64(ptr %b, i8 0, i64 4096, i1 true)
  call void asm sideeffect "", "r,~{memory}"(ptr %b)
  ret void
}
define i64 @memset_only(i64 %x) {
  call void @by_memset()
  ret i64 %x
}
define i64 @store_only(i64 %x) {
  call void @by_store()
  ret i64 %x
}
define i64 @memset_with_barrier(i64 %x) {
  call void @by_memset_barrier()
  ret i64 %x
}
declare void @llvm.memset.p0.i64(ptr, i8, i64, i1)

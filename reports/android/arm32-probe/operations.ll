define i128 @mul_wide(i64 %a, i64 %b) { %x = zext i64 %a to i128 %y = zext i64 %b to i128 %p = mul i128 %x, %y ret i128 %p }
define i64 @mul64(i64 %a, i64 %b) { %p = mul i64 %a, %b ret i64 %p }
define i128 @mac(i64 %a, i64 %b, i128 %c) { %x = zext i64 %a to i128 %y = zext i64 %b to i128 %p = mul i128 %x, %y %s = add i128 %p, %c ret i128 %s }
define i64 @carry(i64 %a, i64 %b, i1 %c) { %x = zext i64 %a to i128 %y = zext i64 %b to i128 %z = zext i1 %c to i128 %s = add i128 %x, %y %t = add i128 %s, %z %h = lshr i128 %t, 64 %r = trunc i128 %h to i64 ret i64 %r }
declare {i64, i1} @llvm.uadd.with.overflow.i64(i64, i64)
define i64 @carry2(i64 %a, i64 %b) { %p = call {i64, i1} @llvm.uadd.with.overflow.i64(i64 %a, i64 %b) %c = extractvalue {i64, i1} %p, 1 %r = zext i1 %c to i64 ret i64 %r }
define i64 @shl(i64 %a, i64 %n) { %p = shl i64 %a, %n ret i64 %p }
define i64 @lshr(i64 %a, i64 %n) { %p = lshr i64 %a, %n ret i64 %p }
define i128 @lshr128(i128 %a, i128 %n) { %p = lshr i128 %a, %n ret i128 %p }
define i64 @fsh(i64 %a, i64 %b) { %r = call i64 @llvm.fshl.i64(i64 %a, i64 %b, i64 13) ret i64 %r }
declare i64 @llvm.fshl.i64(i64, i64, i64)
define i64 @udiv(i64 %a, i64 %b) { %p = udiv i64 %a, %b ret i64 %p }
define i64 @udivc(i64 %a) { %p = udiv i64 %a, 1000000007 ret i64 %p }
define i64 @sel(i1 %c, i64 %a, i64 %b) { %p = select i1 %c, i64 %a, i64 %b ret i64 %p }
define i64 @cas(ptr %p, i64 %a, i64 %b) { %r = cmpxchg ptr %p, i64 %a, i64 %b seq_cst seq_cst %v = extractvalue {i64, i1} %r, 0 ret i64 %v }

# each small thing issue draft 8 names: does the compiler take it now?
t=$(mktemp -d); try() { mkdir -p $t/$1/sub; printf 'Package { name: "%s", version: "0.1.0" }\n' $1 > $t/$1/package.blood; printf 'namespace %s\n%s\n' $1 "$2" > $t/$1/lib.blood; [ -n "${3:-}" ] && printf 'namespace %s.sub\n%s\n' $1 "$3" > $t/$1/sub/s.blood
  o=$(cd $t/$1 && $B check . 2>&1); if [ $? = 0 ]; then echo "  $1: ACCEPTED"; else echo "  $1: refused: $(echo "$o" | grep -m1 -E 'error|reject' | cut -c1-170)"; fi; }
try wide 'pub fn f(a: u128, b: u128) -> u128 { a * b }'
try arrlen 'const N: u64 = 32
pub fn f(a: [u8; N]) -> u8 { a[0] }'
try arrgen 'pub struct P<const N: u64> { v: [u8; N] }'
try trycatch 'pub enum E { Bad }
fn g(x: u64) -> u64 fails { E } { if x > 3 { fail E.Bad }; x }
pub fn f(x: u64) -> u64 { try g(x) catch { .Bad => 0 } }'
try trycatch2 'pub enum E { Bad }
fn g(x: u64) -> u64 fails { E } { if x > 3 { fail E.Bad }; x }
pub fn f(x: u64) -> u64 { try { g(x)? } catch { .Bad => 0 } }'
try privsame 'pub fn f(s: privsame.sub.S) -> u64 { s.hidden }' 'pub struct S { priv hidden: u64 }'
try xchacha 'pub fn f() -> bool { let _ = std.crypto.xchacha20_poly1305_seal; true }'
rm -rf $t

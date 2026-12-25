. /home/user/wt/p.env; R=/tmp/claude-0/s/624822273889/scratchpad/regs; CASE=/tmp/claude-0/s/624822273889/scratchpad/scrub/passkey/case
go(){ # compiler-dir pkgdir out [opt]
 use $1; (cd $R/$2; rm -f $3.a; $B build . --release $4 $5 --emit staticlib -o $3.a > $3.log 2>&1 || tail -3 $3.log); [ -f $R/$2/$3.a ] || return; clang $R/pk.o $R/stub.o $R/$2/$3.a -lpthread -lm -ldl -o $R/$2/$3.run && echo "== $1 $2 $4 $5" && $R/$2/$3.run $CASE; }

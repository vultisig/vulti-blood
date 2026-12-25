. /tmp/claude-0/s/624822273889/scratchpad/scrub/demo.sh; set +e
v cs cs_stock; rm -f cs_stock/lib.a
(unset BLOOD_CACHE_DIR BLOOD_STD_STORE BLOOD_DB; cd cs_stock && blood build . --release --emit staticlib --emit-header v.h -o lib.a) > cs_stock.blog 2>&1 || tail -5 cs_stock.blog
clang $P/cs2.o cs_stock/lib.a -lpthread -lm -ldl -o cs_stock/run2 && python3 $P/cs2.py residue $S/cases2 cs_stock/run2

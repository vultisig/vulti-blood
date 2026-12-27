#!/bin/sh
# check-mac.sh <out of mac-variants.sh> : sizes of the library linked whole, then the two crashes in a C host
# linked against it, stripped, and resolved with the symbol file.
set -eu; B=$(cd "$1" && pwd); here=$(cd "$(dirname "$0")" && pwd); cd "$B"
printf '{ global: vb_*; vulti_blood_*; local: *; };\n' > exports.map
size_of() { size -A "$1" | awk -v s="$2" '$1==s{print $2}'; }
echo "variant | shared, linked | stripped | .text | .blood_blame | .eh_frame"
for cc in own clang; do for v in plain sym strip; do
  clang -shared -fuse-ld=lld -o $cc.$v.so -Wl,--whole-archive $cc.$v.a -Wl,--no-whole-archive -Wl,--version-script=exports.map -Wl,--gc-sections -Wl,--build-id=sha1 -lm -ldl -lpthread
  llvm-objcopy --strip-all $cc.$v.so $cc.$v.ship.so
  [ $v != sym ] || llvm-objcopy --only-keep-debug $cc.$v.so $cc.$v.so.debug
  echo "$cc $v | $(stat -c%s $cc.$v.so) | $(stat -c%s $cc.$v.ship.so) | $(size_of $cc.$v.ship.so .text) | $(size_of $cc.$v.ship.so .blood_blame) | $(size_of $cc.$v.ship.so .eh_frame)"
done; done
echo "symbol files: own $(stat -c%s own.sym.so.debug), clang $(stat -c%s clang.sym.so.debug)"
good=0
for cc in own clang; do
  clang -I. -O1 -fno-omit-frame-pointer "$here/host.c" $cc.sym.a -o $cc.host -fuse-ld=lld -Wl,--gc-sections -Wl,--build-id=sha1 -lm -ldl -lpthread
  llvm-objcopy --only-keep-debug $cc.host $cc.host.debug; llvm-objcopy --strip-all $cc.host $cc.host.ship
  echo "== $cc trap"; ./$cc.host.ship 1 > $cc.trap.txt 2>&1; cat $cc.trap.txt
  echo "== $cc bad pointer"; got=0; ./$cc.host.ship 2 > $cc.segv.txt || got=$?; [ $got = 139 ]; cat $cc.segv.txt
  echo "-- resolved"
  while read -r what off; do llvm-symbolizer --obj=$cc.host.debug --inlines ${off#+} | paste -sd' ' | sed "s|^|$what $off |;s| /[^ ]*/| |g" | cut -c1-220; done < $cc.segv.txt | tee $cc.segv.sym
  grep -q 'read_bad_pointer.*crash.blood:12' $cc.segv.sym && grep -q 'middle.*crash.blood:18' $cc.segv.sym && grep -q ' vb_mac_test_crash ' $cc.segv.sym && good=$((good+1))
  grep -q 'bounds_check in .*read_past_end at .*crash.blood:7' $cc.trap.txt && good=$((good+1))
done
echo "resolved: $good of 4"; [ $good = 4 ]
# Without the crash table (--strip-blame): the shipped file has no names; the unstripped link of the same
# build is its symbol file, names only.
left=0
for cc in own clang; do
  clang -I. -O1 -fno-omit-frame-pointer "$here/host.c" $cc.strip.a -o $cc.nb -fuse-ld=lld -Wl,--gc-sections -Wl,--build-id=sha1 -lm -ldl -lpthread
  llvm-objcopy --strip-all $cc.nb $cc.nb.ship
  echo "== $cc without the table"; ./$cc.nb.ship 1; got=0; ./$cc.nb.ship 2 > $cc.nb.txt || got=$?; [ $got = 139 ]
  while read -r what off; do llvm-symbolizer --obj=$cc.nb ${off#+} | head -2 | paste -sd' ' | sed "s|^|$what $off |"; done < $cc.nb.txt | cut -c1-200 | tee $cc.nb.sym
  ! grep -q 'read_bad_pointer' $cc.nb.sym || left=$((left+1))
  echo "names of the probe in the shipped file: $(strings $cc.nb.ship | grep -c 'mac\.crash\.' || true); in the normal one: $(strings $cc.host.ship | grep -c 'mac\.crash\.')"
done
echo "bad pointer named from the unstripped link: $left of 2"; [ $left = 2 ]

#!/bin/sh
# run.py finds what it is there for: each copy of the library has one thing broken, and must be refused.   broken.sh <a new folder>
set -eu
here=$(cd "$(dirname "$0")" && pwd); root=$here/../..; mkdir -p "$1"; w=$(cd "$1" && pwd); n=0 bad=0
while IFS='|' read -r what file edit; do
    n=$((n + 1)); d=$w/$n; mkdir -p "$d/cache"
    ( export BLOOD_CACHE_DIR="$d/cache"
      if ! "$root/mac/blood-ffi/build.sh" -o "$d/lib" --edit "$edit" "$file" > "$d/log" 2>&1; then echo "NOT BUILT  $what"; tail -3 "$d/log"
      elif python3 "$here/run.py" "$d/lib" > "$d/said" 2>&1; then echo "MISSED     $what"
      else echo "caught     $what: $(grep -E '^WRONG|Error' "$d/said" | tail -1 | cut -c1-110)"; fi > "$w/$n.said"; rm -rf "${d:?}" ) &
    [ $((n % ${JOBS:-3})) -ne 0 ] || wait
done <<L
the boxes in the other order|mac/picture_backup.blood|s/hex_str(boxes\[..BOX\])/hex_str(boxes[BOX..2 * BOX])/
the member's name|mac/picture_backup.blood|s/get("keys")/get("key")/
a box of any length is taken|mac/picture_backup.blood|s/b.len() == 2 \* BOX && b\[0\]/b[0]/
the second box's form is not looked at|mac/picture_backup.blood|s/ && b\[BOX\] == FORMAT//
no boxes are written|mac/activity.blood|s/if boxes.len() != 0 { public/if boxes.len() == 0 { public/
a code passes for a picture|mac/emergency.blood|s/.Share { .. } => .Err(.NotAPair)/.Share { .. } => .Err(.OtherVault)/
the epochs are not compared|emergency/emergency.blood|s/if a.epoch != b.epoch { fail .NotAPair }//
a pair of another vault is taken|mac/opening.blood|s/"this backup needs its code"/"these keys weren't made together"/
the public key is not compared|emergency/emergency.blood|s/fail .OtherVault/fail .NotAPair/
the vault's owner is not looked at|mac/activity.blood|s/if !owns { return mac.opening/if false { return mac.opening/
L
wait
for i in $(seq 1 $n); do cat "$w/$i.said"; done
! grep -hE "^MISSED|^NOT BUILT" "$w"/*.said > /dev/null || bad=1
exit $bad

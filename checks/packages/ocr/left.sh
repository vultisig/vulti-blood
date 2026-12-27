#!/bin/sh
# left.sh APP LIB PHOTOS: left.py on every photo, on one thread and on three;
# and that it finds what is left unwiped.
here=$(cd "$(dirname "$0")" && pwd); r=0
for t in 1 3; do
  o=$(ls "$3"/*.raw | BLOOD_THREADS=$t xargs -P 4 -n 1 python3 "$here/left.py" "$1" "$2"); echo "$o" | awk -v t=$t '{l+=$2; f+=$5; p+=$8; g+=$12} END {printf "threads %d: of %d lines read, %d found; of %d runs of pixels, %d found, in %d photos\n", t, l, f, p, g, NR; exit f+g>0}' || r=1
done
LEFT=1 python3 "$here/left.py" "$1" "$2" "$(ls "$3"/*.raw | head -1)" || { echo "the search finds nothing at all"; r=1; }
exit $r

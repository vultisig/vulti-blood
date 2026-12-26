#!/bin/sh
# Posts to anomalyco/blood every draft named in READY that is not yet in posted.tsv.
# Run from this folder with `gh` signed in. Stops at the first failure.
# A draft's line 1 is "Title: ...", line 2 "Labels: ...", the rest is the body.
# Labels are not sent: an outside account cannot set them.
set -e
touch posted.tsv
for f in $(grep -v '^#' READY); do
  if grep -q "^$f	" posted.tsv; then echo "already posted: $f"; continue; fi
  title=$(sed -n '1s/^Title: //p' "../$f.md")
  [ -n "$title" ] || { echo "no title in $f"; exit 1; }
  tail -n +3 "../$f.md" | sed '1{/^$/d}' > "/tmp/issue-body-$$.md"
  url=$(gh issue create --repo anomalyco/blood --title "$title" --body-file "/tmp/issue-body-$$.md")
  printf '%s\t%s\n' "$f" "$url" >> posted.tsv
  echo "posted: $f $url"
  sleep 20
done
rm -f "/tmp/issue-body-$$.md"

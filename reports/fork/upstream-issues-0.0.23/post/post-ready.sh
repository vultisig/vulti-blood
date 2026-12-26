#!/bin/sh
# Posts to anomalyco/blood every draft named in READY that is not yet in posted.tsv.
# Run from this folder with `gh` signed in. Stops at the first failure.
# A draft's line 1 is "Title: ...", line 2 "Labels: ...", the rest is the body.
# A comment's line 1 is "Comment-on: N", line 2 "Status: CLEARED ...", the rest is the comment.
# Labels are not sent: an outside account cannot set them.
set -e
touch posted.tsv
for f in $(grep -v '^#' READY); do
  if grep -q "^$f	" posted.tsv; then echo "already posted: $f"; continue; fi
  tail -n +3 "../$f.md" | sed '1{/^$/d;}' > "/tmp/issue-body-$$.md"
  on=$(sed -n '1s/^Comment-on: //p' "../$f.md")
  if [ -n "$on" ]; then
    # A comment on an existing issue: line 2 must say it is cleared.
    sed -n '2p' "../$f.md" | grep -q '^Status: CLEARED' || { echo "not cleared: $f"; exit 1; }
    url=$(gh issue comment "$on" --repo anomalyco/blood --body-file "/tmp/issue-body-$$.md")
  else
    title=$(sed -n '1s/^Title: //p' "../$f.md")
    [ -n "$title" ] || { echo "no title in $f"; exit 1; }
    url=$(gh issue create --repo anomalyco/blood --title "$title" --body-file "/tmp/issue-body-$$.md")
  fi
  printf '%s\t%s\n' "$f" "$url" >> posted.tsv
  echo "posted: $f $url"
  sleep 20
done
rm -f "/tmp/issue-body-$$.md"

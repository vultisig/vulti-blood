#!/bin/sh
# Files the four reviewed issues in anomalyco/blood from your own GitHub account.
# Run from this folder, with `gh` signed in. One issue per run of the loop; stops at the first failure.
set -e
for f in 01-view-escapes-regression 02-volatile-zero-helper-dropped 03-release-cc-ignored-for-cdylib 04-blood-swift-calls-twice; do
  gh issue create --repo anomalyco/blood --title "$(cat "$f.title")" --body-file "$f.body.md"
done

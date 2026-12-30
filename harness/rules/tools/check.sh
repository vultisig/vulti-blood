#!/bin/bash
# check.sh TAG: bindings, workspace tests, clippy, fmt, typechecks, in align-rules
W=${WT:-/Users/dev/Dev/Vulti/worktrees/align-rules}; S=/private/tmp/claude-501/s/599319929471/scratchpad/smallrules; O=$S/c-$1; mkdir -p $O
cd $W || exit 1; . scripts/env.sh; cargo fmt --all --check || echo "NOT FORMATTED"
[ -n "$NOBIND" ] || { sh scripts/build-bindings.sh > $O/bind.log 2>&1; echo "bindings exit $?: $(tail -1 $O/bind.log)"; }
bash $S/core.sh $W $O
for r in on off; do bash $S/types.sh $W $S/ap $r | grep -v 'exit 0; 0 errors' ; done; echo types done

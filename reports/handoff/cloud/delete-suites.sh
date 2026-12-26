#!/bin/bash
# delete-suites.sh OUT WORKTREE BASE DEL SEED 1|2 : every suite of a deletion branch (1), then release, bindings and the differential (2), one at a time.
# BASE: the align-agent tip; DEL: the deletion branch. 1 takes about 1 h 40, 2 about 1 h. VULTI_CLONE holds both.
export VB_OUT=$1 LC_ALL=C.UTF-8; O=$1 W=$2 A=$3 D=$4 N=$5; J=$(cd "$(dirname "$0")" && pwd); . /opt/vt/env.sh
[ "$6" = 2 ] || { mkdir -p $O/bin; cp $J/suite.sh $J/onnx-stub.sh $O/bin/; bash $O/bin/suite.sh $W s rust native engine-on engine-off desktop-on desktop-off android-on android-off; cat $O/s.status; exit; }
bash $O/bin/suite.sh $W s release bindings
cd "$J/../../.."; export VULTI_CLONE=${VULTI_CLONE:?} VB_JNA=/opt/vt/jna-5.17.0.jar VB_TARGET=$O/rt; R=$O/run T=target/release
r() { l=$1; shift; "$@" > $O/$l.log 2>&1; echo "$l exit=$?" >> $O/diff.status; }
r build cargo build --locked --release -p vb-agent-tools
tail -1 $O/diff.status | grep -q "exit=0" || { echo "the harness did not build: nothing compared, see $O/build.log"; exit 1; }   # else an old binary would run
r b-wrap bash harness-agent-tools/build-runners.sh $R/wrap $A wrap; export VB_SKIP_CORE=1
r b-del bash harness-agent-tools/build-runners.sh $R/del $D wrap; r b-off bash harness-agent-tools/build-runners.sh $R/off $A off
r 3way-wrap $T/threeway $R/wrap 20000 $N kotlin; r 3way-del $T/threeway $R/del 20000 $N kotlin; r 3way-del2 $T/threeway $R/del 20000 $((N+10)) kotlin; r 3way-off $T/threeway $R/off 20000 $((N+1)) kotlin
for x in wrap del off; do r attacks-$x $T/attacks $R/$x kotlin; done
r fuzz $T/fuzz 2000000 $((N+11)); STATES=20000 r model $T/model
cat $O/s.status $O/diff.status

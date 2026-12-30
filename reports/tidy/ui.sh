#!/bin/bash
# ui.sh <label>: the app's workspace from /home/user/tidy as it lies, built, and its fast tests
export PATH=/opt/b25/fork:$PATH BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1 BLOOD_SRC=/opt/b25/ui BLOOD_STD_STORE=/opt/b25/ui-std BLOOD_JOBS=4
S=$SCRATCH; W=$S/ui-ws; out=$S/ui-$1; rm -rf $out; mkdir -p $out
( /home/user/tidy/blood/ui_app/workspace.sh $W >$out/workspace.log 2>&1; echo "workspace rc=$?"
  cd $W && blood build app.main -o $W/built >$out/build.log 2>&1; echo "build rc=$?"
  blood test app --skip-tag slow < /dev/null >$out/test.log 2>&1; echo "test rc=$? | $(tail -1 $out/test.log | cut -c1-160)"
  echo DONE ) >$out/summary 2>&1

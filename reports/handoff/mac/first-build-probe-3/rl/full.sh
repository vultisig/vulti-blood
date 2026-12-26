#!/bin/zsh
python3 - <<P
import json; j=json.load(open("$RELAY/blood.json")); json.dump({"derp_tls_port": j["Nodes"][0]["DERPPort"]}, open("$RELAY/live.json","w"))
P
exec sandbox-exec -D HOME=$HOME -f /private/tmp/claude-501/s/599319929471/scratchpad/mac3/tc/meas/iso.sb python3 -u /private/tmp/claude-501/s/599319929471/scratchpad/mac3/a3/src/checks/net/libtailcat/live.py /private/tmp/claude-501/s/599319929471/scratchpad/mac3/tc/go/libtailcat.dylib /private/tmp/claude-501/s/599319929471/scratchpad/mac3/a3/tc-blood-ssl/libtailcat.dylib $RELAY/live.json blood-blood

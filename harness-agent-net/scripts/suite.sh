#!/bin/sh
# The whole comparison, about 13 minutes, in four parts at once:
# suite.sh <agentnet-compare> <original> <blood> <folder for f1.txt ... f4.txt>
# <blood>: made by build.sh with VB_AGENT_TRIAL=1, or it does not read the file of hosts.
# VB_AGENTNET_KT: the folder kotlin/build.sh made. Words after the two programs
# of agentnet-compare choose scenarios by part of their name; -v first prints all.
c=$1 a=$2 b=$3 out=$4
mkdir -p "$out"
"$c" "$a" "$b" command "first start" "join, acc" "join, ref" "join, wrong" "join, hosts" "one of several" "older host" "slow wire" "big package" "join, addresses" "join, files" "join, again" "badly" > "$out/f1.txt" 2>&1 &
"$c" "$a" "$b" "nobody there" "nothing listens" "silent" "thinks" > "$out/f2.txt" 2>&1 &
"$c" "$a" "$b" "bad packages" "malformed" "damaged" "half-written" > "$out/f3.txt" 2>&1 &
"$c" "$a" "$b" "mcp," "sync," "original's files" "Blood's files" > "$out/f4.txt" 2>&1 &
wait
tail -qn1 "$out"/f?.txt

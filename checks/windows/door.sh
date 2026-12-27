#!/bin/bash
# door.sh PROGRAMS      in Git Bash on a real Windows: the helpers' sockets (doors_win.blood, c/door.c). Wine 9 has no such sockets. Puts a program named
# chrome.exe under Program Files and takes it away again: for a machine that is thrown away.
set -u; p=$(cd "$1" && pwd) t=$(mktemp -d) f=$(cygpath -w "$t"); B="$f\\browser.sock" A="$f\\agent.sock"
is() { local got; got=$(cat); if [ "$got" = "$2" ]; then echo "ok   $1"; else echo "FAIL $1: \"${got:0:200}\", not \"$2\""; fi | tee -a "$t/lines"; }
run() { "$@" 2>&1 | tr -d '\r'; }
cp "$p/caller.exe" "$t/vulti-native-host.exe"; cp "$p/caller.exe" "$t/vulti-mcp.exe"; cp "$p/caller.exe" "$t/stranger.exe"; mkdir "$t/other"; cp "$p/caller.exe" "$t/other/vulti-native-host.exe"
F=$(cygpath -u "$PROGRAMFILES")/vulti-door-test; mkdir -p "$F"; cp "$p/caller.exe" "$F/chrome.exe"; cp "$p/caller.exe" "$F/notepad.exe"; cp "$p/caller.exe" "$t/chrome.exe"
"$p/keys-port.exe" door "$f" > "$t/said" 2>&1 & app=$!; for _ in $(seq 50); do [ -e "$t/agent.sock" ] && break; sleep 0.1; done
H="$f\\vulti-native-host.exe"
run "$t/vulti-native-host.exe" talk "$B" abc defg | is "the browser's helper is heard, twice on one connection" "$(printf 'browser-:cba\nbrowser-:gfed')"
run "$t/vulti-mcp.exe" talk "$A" abc | is "the agents' helper at its own socket" "agent-:cba"
run "$t/vulti-mcp.exe" talk "$B" abc | is "but not at the browser's" closed
run "$t/stranger.exe" talk "$B" abc | is "another program is not heard" closed
run "$t/other/vulti-native-host.exe" talk "$B" abc | is "nor one of the same name elsewhere" closed
run "$F/chrome.exe" start "$H" talk "$B" abc | is "a browser under Program Files that started the helper is known" "browser+:cba"
run "$F/chrome.exe" start "$H" talk "$B" abc defg | is "for each frame" "$(printf 'browser+:cba\nbrowser+:gfed')"
run "$F/notepad.exe" start "$H" talk "$B" abc | is "another program there is no browser" "browser-:cba"
run "$t/chrome.exe" start "$H" talk "$B" abc | is "nor is one named as a browser in a folder of the account's" "browser-:cba"
run "$F/chrome.exe" start "$f\\vulti-mcp.exe" talk "$A" abc | is "the agents' socket knows no browser" "agent-:cba"
run "$t/vulti-native-host.exe" talk "$B" '#1048000' | is "a frame of nearly 1 MiB" "browser- and 1048009 bytes"
run "$t/vulti-native-host.exe" talk "$B" '#1048577' | is "one that is longer than 1 MiB is not read" closed
run "$t/vulti-native-host.exe" talk "$B" '#0' | is "an empty frame is one" "browser- and 9 bytes"
run "$t/stranger.exe" hold "$B" 80 | is "80 strangers at once" held; sleep 1
run "$t/vulti-native-host.exe" talk "$B" abc | is "and the helper is heard after them" "browser-:cba"
for i in $(seq 20); do run "$t/vulti-native-host.exe" talk "$B" "n$i" > "$t/o$i" & w="${w:-} $!"; done; wait $w; cat "$t"/o? "$t"/o?? | sort -u | wc -l | tr -d ' ' | is "20 helpers at once, each its own answer" 20
timeout 20 "$p/keys-port.exe" door "$f" > "$t/second" 2>&1 & two=$!; sleep 2
run "$t/vulti-native-host.exe" talk "$B" abc | is "a second app leaves the first one's sockets alone" "browser-:cba"; kill $two 2>/dev/null; wait $two 2>/dev/null
run "$t/vulti-native-host.exe" talk "$B" stop | is "it stops" "browser-:pots"
for _ in $(seq 60); do kill -0 $app 2>/dev/null || break; sleep 0.1; done; if kill -0 $app 2>/dev/null; then echo hangs; kill $app; else tail -1 "$t/said" | tr -d "\r"; fi | is "and ends" "stopped; another process had a socket: false"
ls "$t" | grep -c '\.sock$' | is "and its sockets' files are gone" 0
# The helpers themselves, built to go where a variable says.
mkdir "$t/h"; f="$f\\h"; cp "$p/test-helpers/"*.exe "$t/h/"; export VULTI_BROWSER_SOCKET="$f\\browser.sock" VULTI_AGENT_SOCKET="$f\\agent.sock"
run "$F/chrome.exe" host "$f\\vulti-native-host.exe" '{"type":"query"}' | is "the native host says that the app is not there" "$(printf '{"ok":false,"error":"Vulti app did not start"}\nended 0')"
printf '{"id":7,"x":1}\n' | run "$t/h/vulti-mcp.exe" | is "so does the MCP server" '{"jsonrpc":"2.0","id":7,"error":{"code":-32000,"message":"The Vulti app did not start"}}'
"$p/keys-port.exe" door "$f" > "$t/said" 2>&1 & app=$!; for _ in $(seq 50); do [ -e "$t/h/agent.sock" ] && break; sleep 0.1; done
run "$F/chrome.exe" host "$f\\vulti-native-host.exe" abc defg | is "the native host carries a browser's messages, and is known as a browser's" "$(printf 'browser+:cba\nbrowser+:gfed\nended 0')"
run "$t/chrome.exe" host "$f\\vulti-native-host.exe" abc | is "of a program that is no browser it is not" "$(printf 'browser-:cba\nended 0')"
run "$F/chrome.exe" host "$f\\vulti-native-host.exe" '#1048000' '#1048577' abc | is "one over 1 MiB is refused and the next goes on" "$(printf 'browser+:%s and 1048009 bytes\n{"ok":false,"error":"Message too large"} and 40 bytes\nbrowser+:cba\nended 0' "$(printf 'x%.0s' $(seq 51))")"
printf 'abc\n\ndefg\n' | run "$t/h/vulti-mcp.exe" | is "the MCP server carries lines" "$(printf 'agent-:cba\nagent-:gfed')"
printf 'stop\n' | run "$t/h/vulti-mcp.exe" | is "and it stops" "agent-:pots"; wait $app
# Counted from the lines: each check is at the end of a pipe, where a variable is lost.
rm -r "$F"; good=$(grep -c '^ok ' "$t/lines") bad=$(grep -c '^FAIL' "$t/lines"); echo "$good good, $bad bad"; [ "$bad" = 0 ] && [ "$good" = 27 ]

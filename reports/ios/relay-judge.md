# Who judges a relay on the iPhone

2026-12-30, branch `vulti-wip/ios-judge-shell`, over `vulti-wip/ios-judge` 1e522fc6d (the iroh session's: Apple's judge, `ui_shell.judge` and `AskApple`) and main 7b51502d4. Decisions 29 and 33: on iOS Apple judges a relay's certificates; no pins, no list of roots in the app. **Apple's judge itself has not been asked anything yet: that needs a Mac.**

On main the entry gave `libtailcat.Trust.System`. An iPhone is a macOS to Blood and tells no roots, so the built-in ones decided and Apple was never asked.

| The rule | How |
|---|---|
| Apple judges tailcat's relays and iroh's | `AskApple`, provided where the road is opened (`vulti-wip/ios-judge`) |
| Nobody given: refused, and no list of roots in Apple's place | `workspace.sh` makes `Trust.System` say `Nobody` in the iPhone's workspace, for tailcat and iroh alike: no relay is dialled. It stops if the entry names `Trust.System` |
| A simulator build links | `build.sh` names Security, which only a phone's build had |

The app's other requests (the Help download, the breach check) are not relays and do not pass this judge: `reports/net/for-the-app.md`, open there.

## Run, on Linux

`ios/ui_shell/check/judge.sh <an iOS workspace>`: the entry's own layer over a stand-in for Apple's answer, and libtailcat, road and TLS as the app has them, with a relay of this computer that has a self-made certificate. Compiler: the fork's 0.0.25.

| | |
|---|---|
| Apple says yes | connected: every connection brought a request |
| Apple says no | every connection ended at the certificate; no request |
| Nobody is given | not dialled |
| `BREAK=roots`: `Trust.System` as on other systems | fails, as it should: 2 of 3 |
| `BREAK=yes`: a layer that says yes to all | fails, as it should: 2 of 3 |
| An entry with `Trust.System` in it | `workspace.sh` stops |
| `idle.sh`, `idle-net.sh` with `MOST=5` | asleep; 0 too often |

This is tailcat's side. iroh's is the same question to the same service (`engine.blood`, `judge`), run by the iroh session: 18 of 18.

The whole iPhone app as a library, not linked: simulator 44,866,024 bytes, phone 44,743,080. Main's (d1c40a5d) are 41,764,040 and 41,627,376; most of the difference is iroh.

## Entry for the iOS queue

On the Mac, from this branch, with the fork's 0.0.25. Test keys only; decision 25: at most two connections to a public relay, no loop.

1. **Apple's judge alone.** `H` is a public relay's name. Its chain, the server's own certificate first:
   `openssl s_client -showcerts -servername $H -connect $H:443 </dev/null`, each certificate to DER (`openssl x509 -outform der`), as `1.der,2.der,...`. Then the probe of `blood/ui_shell`, command `judge HOST FILES`:
   - `$H` with its chain: yes. The same chain for `other.example`: no.
   - a self-made certificate for `$H`: no. The good chain with a file of rubbish after it: no.
   - one tailcat relay whose chain ends with the certificate named `derpkey...`: yes.
2. **The simulator, a good chain.** `ios/ui_shell/build.sh sim OUT`: it links. In the app, Add device, so that a code is on the screen; then once
   `lsof -nP -iTCP:443 -sTCP:ESTABLISHED -p <the app's pid>`: a connection that is still there ten seconds later.
3. **The simulator, a self-made chain.** In a worktree that is thrown away, never committed, the app is pointed at a relay on the Mac:

   ```sh
   E="-newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes"
   openssl req -x509 $E -keyout ca.key -out ca.pem -days 2 -subj "/CN=test root"
   openssl req $E -keyout k.pem -out c.csr -subj /CN=localhost
   printf 'subjectAltName=DNS:localhost\nbasicConstraints=critical,CA:FALSE\nkeyUsage=critical,digitalSignature\nextendedKeyUsage=serverAuth\n' > c.ext
   openssl x509 -req -in c.csr -CA ca.pem -CAkey ca.key -CAcreateserial -days 2 -extfile c.ext -out c.pem
   openssl s_server -accept 8443 -cert c.pem -key k.pem -tls1_3 | tee relay.log
   # blood/ui_app/core/way_out.blood, for this build alone: area: "" becomes
   area: "{\"RegionID\":900,\"RegionCode\":\"test\",\"Nodes\":[{\"Name\":\"900a\",\"RegionID\":900,\"HostName\":\"localhost\",\"IPv4\":\"127.0.0.1\",\"IPv6\":\"none\",\"STUNPort\":-1,\"DERPPort\":8443}]}"
   ```

   With a code on the screen `relay.log` has `alert bad certificate` for each connection, and no `GET`. (With that root in the simulator's own trusted ones,
   `xcrun simctl keychain booted add-root-cert ca.pem`, the `GET` comes: that shows it is Apple who is asked.)
4. `ios/ui_shell/build.sh device OUT` with `VB_OVER_INSTALLED=yes`, not installed: it links. Say the size of the program in each case, and of main's built the same way.

Say each as it was: yes or no, with the line of the log. If 1 says no to a good chain, stop there: then no relay works on the iPhone.

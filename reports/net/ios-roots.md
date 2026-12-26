# The relay's certificate on iOS (decision 29)

2026-12-26. An experiment; no cryptographer has read it. **The Mac session has since run its part** (`../handoff/mac/first-build-attempt-4-stack-ios.md`): `ChainJudge.swift` compiles unchanged for macOS, the simulator and iPhone; Apple's judge gives all seven expected answers on the Mac; in a simulator upstream's roots fail with `Error.Io { fault: macos keychain: Function not implemented }`. **Neither Apple's judge nor tailcat has run on iOS, in a simulator or on a phone.** The rest here: RAN: on Linux x86-64. READ: in source.

## Facts for the issue

| | |
|---|---|
| Which road iOS takes | The Darwin tag covers iOS (`compiler/codegen/target_profile.blood:471-486`), so `TlsRoots.Live` calls `darwin_system_trust_roots` there (`std/sys/tls_roots.blood:213-229`). READ |
| What stops it | `darwin_tls_api` asks `dlsym` for 27 names and gives up if one is missing (`std/sys/darwin_tls_roots.blood:115-146`). The first two, `SecTrustSettingsCopyCertificates` and `...CopyTrustSettings`, are in macOS's Security alone, by Apple's documentation. READ |
| What the caller sees | No compile error and no empty set: at run time `IoError`, `ENOSYS`, "macos keychain" (`:274`), which `TrustStore.system()` gives on as `tls.Error.Io` (`pkg/tls/trust.blood:294-298`). READ, **not seen in a run** |
| `dev` | the same lines at `a2f258b4` (2026-12-26 10:30 UTC). READ |
| What upstream says of iOS | `docs/targets.md:21-22, 43`: `ios-arm64`, `ios-sim-arm64`: `staticlib` and `ir`, "cross-compile on macOS (Xcode SDK)", floor iOS 17.4. Nothing on trust |

So the reading in `11-ios-trust.md` holds. To see it happen: `checks/net/tls/roots-probe/run.sh SCRATCH` on a Mac with Xcode and a booted simulator (`xcrun simctl boot "iPhone 16"`, or any). It builds this for `ios-sim-arm64` and runs it; with `host` in the end it says "114 roots" here (RAN):

```blood
let said = provide { std.sys.TlsRoots.Live } { try { "${tls.TrustStore.system()?.len()} roots" } catch { e => "$e" } }
```

## What else our tailcat needs of iOS

What the library imports there, from the IR upstream's compiler makes for `ios-arm64` (RAN on Linux with an empty folder in the place of the SDK, which IR does not need; release, v0.0.23; the symbols nobody defines):

| Used for | Imported | |
|---|---|---|
| waiting | `os_sync_wait_on_address`, `..._with_timeout`, `os_sync_wake_by_address_any`, `_all` | public, **from iOS 17.4**. The app's floor is 17.0 today; **the owner decided on 2026-12-26 to raise it to 17.4**. Not done yet: `deploymentTarget: iOS` in the app's `apple/project.yml` |
| sockets | `kqueue`, `kevent64`, `poll`, `sendto`, `recvfrom`, `getifaddrs`, `getaddrinfo` | there on iOS |
| random | `getentropy` | there on iOS 10 and later. App Store review is known to have refused it as not public; from memory, not looked up: to be checked before anything ships |
| clock | `clock_gettime`, `clock_gettime_nsec_np` | there |
| the runtime | `_NSGetEnviron`, `thread_info`, `task_self_trap`, `sigaction`, `sigaltstack`, `dlopen`, `dlsym` | linked by apps, but its trap handler takes the app's signals: to be looked at beside a crash reporter |

No `__ulock_wait` or other private name is among them, against what #2856 says of iOS builds: that was this library, in release, at v0.0.23; another program or `dev` may differ. That these names link and run on a device is READ from documentation or from memory, not tried. Not in the list, but missing on a phone: news of a changed network (`direct.md`), and what happens to sockets when the app is suspended.

## The shim

The app registers one C function. The library shows it the chain and the host of a connection, and goes on only at a yes.

| | |
|---|---|
| `blood/net/libtailcat/tailcat_judge.h` | `tc_set_chain_judge(judge)`: the one function more, in a header of its own |
| `blood/net/libtailcat/apple/ChainJudge.swift` | the judge: `SecTrustCreateWithCertificates`, `SecPolicyCreateSSL(true, host)`, `SecTrustEvaluateWithError`. **Never compiled** |
| `blood/net/secure/channel.blood` | `Channel.judged`, `question`, `verdict`: the gate |
| `blood/net/tls` | a copy of upstream's `pkg/tls` v0.0.23 (MIT) with a patch of 35 lines (`vulti.patch`) |

**Why a patched `pkg/tls`, not only a hook in ours.** TLS 1.3 sends the certificate encrypted, and upstream's handshake judges it inside, with no way to see it or to answer for it (#372). From outside, one would have to derive the handshake's keys a second time. The patch adds one switch to the client's configuration: the search for a path to a root is left out, and the chain is handed out at the end. `checks/net/tls/upstream.sh` shows that the copy is upstream's and the patch, nothing else. Upstream's own tests over the patched copy: 527 of 527 (RAN).

**What stays in Blood**, also with a judge: that the certificate is for this host, in its time and for a server's use; that the server has its key (CertificateVerify); Finished; all keys. A judge's yes cannot overrule any of it.

**It fails closed:**

1. On iOS without a judge no connection is even opened (`tcb_judge_mode`; `TARGET_OS_IPHONE`, so Catalyst and the others too).
2. The handshake ends in a state that is not open. Our own Finished, without which a server does not begin, is held back with everything else until the yes; what comes is kept unread, 64 KiB at most.
3. Only 1 is a yes. It counts once, for the connection it was asked for, and for 8 seconds.
4. The judge runs on a thread of its own, so it can block without holding up direct paths or a close. If 8 of them hang, nobody else is asked and all are refused.
5. If the judge is taken away between the question's making and its asking, the connection is refused.

Used only on iOS as meant; elsewhere the library reads the system's roots, unless a judge is registered. That is for comparing the two on a Mac.

## What ran

| Check (Linux, both back ends unless said) | |
|---|---|
| `blood test blood/net/secure`: against upstream's TLS server in memory, the flight cut in all ways: asked with the very chain; no byte out and none read before the answer; a no; a second answer; another host, too old, too new: not even asked; early data | 9 of 9, and 3 for the relay's key |
| `live.sh ... judge LIKE_IOS.so`: the library itself, with a stand-in judge, a proxy that keeps what went to the relay, and Tailscale's DERP server; once as built, once built to believe it is on iOS (`CFLAGS=-DTC_NO_SYSTEM_ROOTS`) | 24 of 24, each back end |
| there: no judge on "iOS" | refused, no connection made, though the root was a good one |
| there: yes | works; asked once for each connection, with the relay's certificate to the byte and its host |
| there: 0, 2, -1, 256 | refused; the relay got the ClientHello and nothing more |
| there: a yes after 1 s; after 9.5 s | works; refused, and a close does not wait for the judge |
| there: 20 connections at once | never more than 8 judges waited; all came in by trying again |
| there: a host the certificate is not for | refused by Blood, nobody asked; an alert goes out, as with roots |
| broken copies of the gate and the patch (`checks/net/secure/broken.py`), of the shim (`checks/net/libtailcat/broken.py` 17 to 21) | 19 of 19, and 5 of 5; unbroken ones pass. Two were first caught or missed for the wrong reason, by tests of mine; mended |

The app sees a refusal as it sees any relay that cannot be used: TC_TIMEOUT.

**Not run:** the Swift, on anything; Apple's judge on any chain; a build for iOS; whether iOS lets the judge's thread do what it needs in the background; a relay's real chain through the judge (the test's has one certificate). Residue and constant time: not checked, and the chain is no secret.

## For a cryptographer

1. The order is changed: in upstream the chain is judged when it arrives, before CertificateVerify and Finished are read. With a judge it is judged last. Until then the client has done a key exchange with, and checked a signature of, someone nobody vouched for; it has sent nothing but its hello. Is there anything an unjudged server gains by that?
2. The session's application keys exist while the judge thinks, up to 8 seconds.
3. Apple's judge and Blood's each parse the leaf. A certificate the two read differently: Blood takes the key it checked the signature with from its own reading, Apple vouches for its own. Both see the same bytes.
4. Blood's checks on the leaf are stricter than Apple's in places (`x509_leaf_fault`), so a relay may be refused that Safari would take.
5. Revocation and Certificate Transparency are Apple's business in that call, and are asked by nobody where Blood reads the roots.

## For the Mac agent

V is this repository, H the folder of the app's `tailcat.h`.

The app's iOS floor becomes 17.4 (owner, 2026-12-26): `deploymentTarget: iOS: "17.4"` in `apple/project.yml`, on the private branch, and the project made again.

```sh
$V/checks/net/tls/roots-probe/run.sh /tmp/probe host      # "... roots"
$V/checks/net/tls/roots-probe/run.sh /tmp/probe           # simulator: the error for 11-ios-trust.md
$V/checks/net/libtailcat/mac.sh $H GO.dylib /tmp/tc-mac   # as in status.md; leaves region.json
$V/checks/net/libtailcat/judge-mac.sh $H /tmp/tc-mac      # Apple's judge beside the roots: true, false, true; yes, no, no, no
$V/checks/net/libtailcat/build.sh $H /tmp/tc-ios --target ios-arm64      # CC="xcrun --sdk iphoneos clang -target arm64-apple-ios17.4"
```

In the app, for iOS: add `tailcat_judge.h` beside `tailcat.h` and to its module map (`header "tailcat_judge.h"`), add `ChainJudge.swift`, and call `ChainJudge.register()` before the first node is made, also in extensions that make one. This is the one place where the Swift does change, and only for iOS.

When upstream has an answer for #372 or iOS, the copy of `pkg/tls` and the patch go.

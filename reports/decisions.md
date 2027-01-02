# Owner's decisions

2026-12-24, late: "for your questions to me - i will go with your
recommendations". The recommendations were the ones in
`reports/archive/early/rust-core-alignment.md` and in the coordinator's messages:

1. **File and folder order:** one fixed order on every platform (no
   collation crate).
2. **Look-alike usernames** (é as one or two code points): different
   usernames, as Kotlin already treats them; Apple becomes strict.
3. **Unicode hosts / IDNA:** not now (would need a new crate).
4. **Search:** by code point.
5. **A title starting with an invisible space:** filed under its letter.
6. **Agent tools:** the user confirms in the app before the first fill on
   a site the login did not have when it was allowed (`vulti_set_site`,
   `vulti_start_rotation`, `vulti_check_signin`).
7. **`vulti-agent` in Rust:** yes, after the agent tools are in the core.
8. **WebAssembly in the extension:** no. **Watch apps:** nothing new.
9. **Shared hosting:** the core separates customers of shared-hosting
   suffixes (agreed earlier the same day).
10. **Push:** to the public repository, as `vulti-admin`, new branches
    only (agreed earlier; the owner knows it discloses the extension fix).

Not covered by this, still open: everything listed as "needs the owner
and a cryptographer" in `reports/hardening/*.md` and `reports/archive/early/phase-7/*`.
Those were reports, not recommendations to change code, and no
cryptographic behaviour, format or parameter is to be changed on the
strength of this message.

## 2026-12-25, to the cloud coordinating session

11. **Wipes of secrets returned by value in the Blood ports** (found in
    `blood/seal`, `reports/crypto/seal.md`): "wait for scrub". The ports are
    not reshaped; the fix is the compiler fork's `vulti/scrub`. Each port's
    report states what copies of secrets are left.

12. **Agent tools, confirmed by the owner on 2026-12-25 ("Confirm both
    rules"):** (i) only the user may discard a pending save that a page may
    have received; (ii) `vulti_set_site` asks for confirmation in the app at
    the move. Both may be coded, in all three paths.

13. **Speed (owner, 2026-12-25):** "Don't accept slow modules. Ask for
    optimisations to target rust speed or better." A Blood port with a public
    operation slower than the Rust is not done. How, and what may not change
    for it: `reports/handoff/cloud/BLOOD-SPEED.md`.

14. **Owner, 2026-12-25 ("I'll take your recommendation on your questions"),
    the coordinator's recommendations as put to the owner:**
    - **Decision 11 amended.** A port may be reshaped for a wipe only where a
      measured patch at the same speed removes key-revealing residue. Keep
      `scalar_into` in p256; apply the sign-frame patches in p256, p384 (with
      `key-not-returned.patch`, which it stands on) and frost. `@scrub`
      remains the answer for the rest. Numbers:
      `reports/crypto/sign-patch-or-scrub.md`.
    - **Importer and 2FA codes** (`reports/alignment/rules.md`, "For the
      owner"): the recommended choice in each of the five, the first first.
    - **Agent tools:** at most 3 agent password changes per login per access
      (commits and settle-keep both count), with the guard that entries an
      agent made leave the history before any the user set; agents stay barred
      from discarding what the browser saved; a tool asks before moving a
      login back to a site the user took it off; a name an agent gave is not
      counted as the user's.
    - **Passkeys:** `okta.com` on `acme.okta.com` is allowed, as browsers do.
    - **`Claude-Session:` lines** in six public commits stay; no new ones.
    - **`harden-quick-race`** may go public once its Swift passes on a Mac.
    - **arm64 emulation downloads:** NOT covered; the coordinator had given no
      recommendation and asks again.

15. **Owner, 2026-12-25 ("I'll take your recommendations"), the two the
    coordinator had put:**
    - **Freeze.** After the release now in flight (p256 and frost with the
      sign-frame patches, p384 bcce485, the batched sjson, then ONE resync of
      blood/shares and one last run of each dependant) the primitives and
      the JSON reader are frozen: later improvements go into a list
      (`reports/crypto/after-freeze.md`), not into the ports. Rows under about
      20 ns are recorded as at the call floor and not worked on. A Blood
      session is closed when its module's final report is pushed.
    - **arm64.** The emulation packages may be downloaded from Ubuntu's
      archive (qemu-user and the arm64 cross libc) and the Rust aarch64
      standard library from static.rust-lang.org, to RUN the ports on
      linux-arm64. Nothing else.

16. **Owner, 2026-12-25 ("I'll take your suggestions"):**
    - **Fork:** the "gets no secret" mark is NOT built now; it is listed in
      the fork's closing report.
    - **Rust nonce residue** (`reports/crypto/sync.md`): a standalone
      reproducer and a report draft for upstream, for the owner to review and
      send privately; nothing is posted by a session. A first session was
      stopped by the model's safety safeguards; the rerun leaves out the
      key-recovery demonstration and cites the literature for it.

17. **Owner, 2026-12-26 ("I'll take your recommendations"), the three the
    coordinator had put:**
    - **Agent tools, third review's finding 4:** the agent's access ENDS
      when the Mac app relaunches; no fields are added to the kept access.
    - **CSV export:** a login with only a username or only notes is
      exported. One commit with a failing test first, in the core and the
      old Swift and Kotlin, on `align-rules`.
    - **Rust nonce on the stack:** the fix in Vulti (the core's existing
      `off_the_stack` round `Passkey::assert`,
      `UnlockedVault::sign_retirement` and `SoftwareIdentity::sign`) is
      written as a PATCH for the owner and a cryptographer to review, with
      measurements. It is applied to no branch.

18. **Owner, 2026-12-26 ("Just fix."), the third review's delta findings B,
    C and D** (alternate sites filled unasked; the user's rename or move
    dropping an agent's waiting password; an agent keeping an old 2FA key
    over a newer one): fixed on the private branch
    `vulti-wip/align-agent-round3`, with A, E and F, each one commit with a
    failing test first, in the core and the old Swift and Kotlin, taking the
    cure that loses nothing and asks the user. `vulti-wip/align-agent` stays
    at 6d59c64 for the delete rebase and the step-4 merge.

19. **Coordinator, 2026-12-26, under the owner's "Just get it done" and
    "Start the UI work for Mac"; the owner may reverse it.** The freeze of
    decision 15 is lifted for ONE purpose: bringing the older ports
    (`totp`, `health`, `usage`, `login_page`, `code_import`,
    `password_import`, `list_model`; `picture`, `picture_key` checked) to
    what the Rust does at 3f6bfc16, with their harnesses moved to that
    commit. No speed work, no other change. The ports of this cloud run stay
    frozen. For the Mac experiment: arm64 only. The way objects are kept
    (key shares as bytes in Swift's memory) is NOT built for the unlock step
    until the owner and a cryptographer have seen it.

20. **Owner, 2026-12-26:** "Always move our fork with upstream. If upstream
    fixes our workarounds then prefer upstream. The goal is to get back to
    upstream direct once their work matches our requirements." So: the
    fork moves to each upstream release (now 0.0.23), and the ports are
    built with it; a
    workaround of ours goes when upstream covers it; the fork keeps a list
    of what it still carries that upstream lacks. Fetching the newer
    upstream compiler is covered. Still no contact with upstream and
    nothing posted.

21. **Owner, 2026-12-26:** a session builds a Blood networking package
    (`blood/net/`) that speaks Bonjour, tailcat and iroh, using upstream as
    much as possible. Allowed downloads for it: the source of libngtcp2
    (1.16 or later) and OpenSSL (3.5 or later), to build upstream's
    `pkg/quic` ("Yes"). Taken by the coordinator as already within the
    rules: the jmdns jar the desktop app's Gradle files pin; tailcat at the
    app's pinned commit with the Go modules its go.sum pins. Loopback only;
    no public relay, tailnet or third-party server.

22. **Owner, 2026-12-26 ("I'll go with your recommendations for
    everything"), the coordinator's open recommendations at that time:**
    - Decision 19 stands (older ports reopened to match 3f6bfc16; arm64
      only for the Mac experiment).
    - Nonce stack patch: all three commits are kept in the patch for
      review, the retirement one included though no test fails without it.
    - Round 3's cure for C (the user's rename or move is stopped with a
      message while an agent's password waits) is accepted.
    - Commit trailers already made by sessions naming the model that did
      the work are left as they are; no history is rewritten.
    - Our Swift generator (vbgen) is kept until upstream's covers lists,
      records, callbacks and wiping; upstream's handles (`std.hot`) and
      packaging are adopted. The stateful Mac calls are built on handles;
      the trap-strands-a-secret case goes to a cryptographer.
    - iroh is the last networking step and may stay Rust longest; any
      change of wire protocol remains the owner's decision.
    - A session assesses, by reading, a Mac UI written in Blood
      (`reports/mac/ui-assessment.md`).
    - The step-4 merge is the cloud finish line for Vulti; round 3 and its
      review run behind it; a new HIGH stops and goes to the owner.

23. **Owner, 2026-12-26:** "I'm happy for u to file issues in upstream
    repos once you qualify the repo, be concise, professional,
    well-prepared and follow their reporting instructions." This replaces
    "do not contact upstream" for ISSUES only (no pull requests, no other
    contact). Before any issue: the repository is qualified (the genuine,
    active upstream; contributing, security and issue instructions read;
    duplicates searched); the fault is reproduced on upstream's current
    release and development branch with a minimal reproducer; the text is
    reviewed by the coordinator. Nothing about the app, its unreleased
    security findings, or any person goes into a public issue. A fault
    that upstream's security policy says to report privately is reported
    that way or held for the owner.

24. **Owner, 2026-12-26**, on the two compiler items held because
    upstream's SECURITY.md routes them privately (a wipe call deleted in
    release builds; masks turned into branches): "I'm happy for you to post
    them as public issues. But be vague about actual exploit paths." So
    they go as public issues, worded as hardening gaps: what the compiler
    does, a minimal reproducer of the behaviour, what is expected. No
    exploit path, no attack recipe, no measurement of what could be
    recovered, nothing about the app. The coordinator told the owner that
    this departs from upstream's stated private channel.

25. **Owner, 2026-12-26**, asked "Why can't we match their library so
    there is no regression on features?", then: "Yes, go for parity and
    allow the public relays". So:
    - `blood/net` aims at feature parity with tailcat and iroh as the app
      uses them, not at a subset: TLS to the relay, selective
      acknowledgement and congestion control, direct paths, moving between
      networks, iroh's relay, iroh's QUIC. Ported from the originals'
      logic, each stage proven against the real peer before the next.
      This replaces "iroh may stay Rust longest" in decision 22; a change
      to the wire protocol remains the owner's.
    - Test peers may connect to Tailscale's and iroh's PUBLIC relays, and
      fetch the relay map the app itself downloads. Test keys only; never
      a real vault, account, tailnet or credential; no load test and no
      malformed traffic against a public server (those stay on loopback
      against our own copy of the server); nothing about the app's
      unreleased findings on the wire.
    - Still nothing ships: the apps keep the Go and Rust libraries. The
      speed bar (decision 13) holds for each stage.
    - Direct paths need machines on two networks: the owner's Mac and a
      cloud session, when the owner attaches it.

26. **Owner, 2026-12-26 08:49 UTC**, typed in the networking session
    (the coordinator read it in that session's record): "Why don't we
    skip iroh for now and just focus on tailcat parity (direct and
    relay)". This narrows decision 25: iroh's relay and QUIC are parked;
    `blood/net` aims at tailcat parity, through a relay and direct. Order:
    TLS to the relay, relay choice, rejoining; selective acknowledgement
    and congestion control; direct paths and moving between networks.
    iroh's relay hosts are not needed. The rest of decision 25 holds.

27. **Owner, 2026-12-26**: "what I want is the first build of a mac-app
    (swift wrapping blood) with iroh removed (using our tailcat port)",
    measured for "speed", "binary size" and "feature parity"; "this will
    be the first large check that what we are doing is correct (porting
    to blood)". So the goal of the Blood stream is now ONE build,
    called the first Mac build:
    - the existing Swift screens over the Blood core (every call the Mac
      app makes), no Rust core linked;
    - tailcat in Blood in place of the Go library, behind the same C
      interface the Swift calls today, so the Swift does not change;
    - iroh taken out of this build (no Rust `vulti-net`): devices reach
      one another by Bonjour and tailcat only. An address's iroh part is
      carried and ignored. This is the experiment build only; released
      apps and the wire format are not changed;
    - three tables against the app as it is built today from 3f6bfc16:
      speed, binary size, and feature parity (every feature: same, 
      missing, or different, with the reason).
    Nothing ships; test vaults only; no cryptographer has read it. Work
    that does not serve this build waits.

28. **Owner, 2026-12-26**: "you can make our repo public, once you check
    the only contributor has been you and vulti-admin". Checked over all
    17 branches and 998 commits: every author is vulti-admin; committers
    are vulti-admin and two machine identities (Claude, GitHub); trailers
    name only Claude models. The coordinator then said that the
    repository holds the private fixes and reviews of holes in versions
    26.6 to 26.8; the owner: "its fine, vulti is not in production yet".
    So `vultisig/vulti-blood` is made public as it is, `vulti-wip/`
    branches included. This ends "agent-tools work goes ONLY to
    vulti-blood ... until I say so" as a secrecy rule; where each branch
    is pushed does not change without the owner's word (no pushes of
    `vulti-wip/` work to `vultisig/vulti`, no pull requests). Before the
    change: no token found on any branch; private-key markers only in
    test vectors and the SSH-key item's own format strings; no personal
    address on main or in any commit message.

29. **Owner, 2026-12-26**, told that the Blood tailcat cannot check the
    relay's certificate on iOS because upstream's `std` has no system
    roots there: "yes, file the iOS roots issue upstream and go with (2)
    for now so we can support ios". So:
    - an issue asking upstream for system roots on iOS is drafted,
      qualified as decision 23 says, and posted by the owner's local
      agent;
    - until upstream has it, on iOS the certificate chain the relay
      presents is handed to Apple's trust evaluation by a small shim on
      the app's side, which answers yes or no for the relay's host name.
      Everything else in the TLS handshake stays in Blood. No bundled
      root list. The shim trusts exactly what the system trusts for that
      host; it adds no exception and no pin.

30. **2026-12-26, the owner, typed in the networking session** (read in
    its record by the coordinating session), asked whether the app's iOS
    floor goes up or stays, since Blood's runtime waits with a call that
    needs iOS 17.4: "Raise iOS floor to 17.4". So:
    - `deploymentTarget: iOS` in the app's `apple/project.yml` goes from
      "17.0" to "17.4", on the private experiment branch only, by the Mac
      session;
    - the macOS floor (14.0 in the app, 14.4 in the experiment) was not
      part of the question and stays open.

31. **2026-12-26, the owner**, asked whether the Mac agent may sign and
    launch the experiment branch's own app ("Vulti Blood", its own bundle
    id), which would use the owner's login keychain: "yes you can". So:
    - the Mac session may sign the branch's app and launch it, under its
      own bundle id, keychain services, port and Bonjour type
      (`APP-IDENTITY.md`); the real app, its vaults and its keychain
      items are not touched or opened;
    - test vaults only, as before; nothing it creates is to be mistaken
      for, or migrated into, the real app.
    Also the owner, same day: "post draft 12 as a public issue".

32. **2026-12-26, the owner**, asked whether to keep iroh in the
    experiment app as a Rust library beside the Blood core and tailcat
    (about 7 MB, by the coordinator's estimate): "yes, build the rust
    iroh shim". So the experiment gets a small Rust static library that
    carries iroh's transport over a C interface; session cryptography
    stays in the Blood core; no crate beyond vulti's lock file. The Blood
    port of iroh stays parked (decision 26).

33. **2026-12-26, the owner**, given in the networking session and
    confirmed to the coordinating session ("yes I told it to add them"):
    the Blood tailcat has Let's Encrypt's roots built in as a fallback
    where the system's roots do not do, as Go's library has. Not on iOS,
    where decision 29 stands: Apple judges the chain, no pins, no bundled
    list.

34. **2026-12-26, the owner**, on the open points of the agent tools:
    "Private merge: i will go with your suggestions to close this out".
    The coordinator's suggestions, so decided:
    - **History:** an agent's change never pushes out a password the
      user set. A full history lets an agent's entry push out only an
      agent's; if only the user's are left, the tool is refused and the
      user settles it. The stored form does not change.
    - **Endless access sheet (finding 7):** after three declined sheets
      in a row from one program, its asks are refused without a sheet
      until the user opens Vulti or ten minutes pass.
    - **H and K (engine):** an agent's save or a second 2FA key that
      finds no login after a rename is kept in Review, never dropped;
      SPEC says an older device still drops it.
    - **Delete:** the delete question names what waits for that login
      and goes with it.
    - **Not decided here, still the owner's:** merging the delete branch
      (it turns the tools on in release builds), and any release.
      For release 26.8 only patch files are prepared, for the two points
      where a password can leave for another site (the review's 1 and 2).
    All of it private, under `vulti-wip/` in vulti-blood; then a third
    private merge and every Linux suite.

35. **2026-12-26, the owner:** "now spool up some sessions and add the
    missing UI stuff we need in our blood fork (secure passwords etc) so
    we can get rid of swift on mac / we did some investigations into UI
    work, so find that first" (the owner named `reports/fork/ui-gaps.md`).
    So five cloud sessions fill the Mac gaps of Blood's `ui` in the fork
    and start the app's screens in Blood (`reports/handoff/ui/BRIEF.md`).
    The Swift app over the Blood libraries stays as the working build
    until the Blood screens can replace it.

36. **2026-12-26, the owner**, asked whether the all-Blood Mac app keeps
    a few lines of Swift so that today's Secure Enclave keys (stored in
    CryptoKit's own form) keep working, or makes new keys and asks for
    enrolment again: "yes that's fine (keeping a bit of swift around)".
    So the existing keys are opened by a small Swift file, unchanged key
    handling; Blood calls it. Security's own keys are not used for
    existing vaults.

37. **2026-12-26, the owner**: "ok keep pushing / get UI gaps closed,
    then port the entire mac app to blood (hybrid) with shims". So after
    the toolkit gaps (decision 35) the whole Mac app, all 221 rows of
    `reports/handoff/mac/baseline-features.md`, is ported to Blood
    screens, not only the first-vault path. "Hybrid with shims": native
    code stays only as small shims where Blood cannot do it (decision 36's
    Swift file for existing Secure Enclave keys, the extensions' principal
    classes, what the shell session lists). Still an experiment under its
    own name and ids; nothing ships; the Swift app stays as the reference.

38. **2026-12-26, the owner**: "right goal: mac app build fully blood ui
    hybrid + shims (only necessary swift). if any gaps, add to our blood
    fork and use." So a gap in the toolkit is closed in vultisig/blood
    (`vulti/ui-*`, merged in `vulti/ui-all`) and used by the app; a screen
    is not left in Swift because the toolkit lacks something. Swift stays
    only where nothing else can do it (decision 36, and what the shell
    session shows must be native). Decision 20 still holds: upstream's
    own when it has it, and a drafted request upstream for each gap.

39. **2026-12-26, the owner**: "and visual parity with the existing UI. I
    don't want to see any UI regression, but I can tolerate anything that
    you think is 'too much effort to replicate, not worth it'". So the
    Blood screens look and behave as the Swift app's: layout, spacing,
    type, colour, icons, animation, light and dark. The coordinator may
    let a difference stand when replicating it costs far more than it is
    worth; every such difference is listed in
    `reports/ui/visual-differences.md` with a picture of both and the
    reason, for the owner to see. A difference not on that list is a fault.

40. **2026-12-26, the owner**: "if you can make it look and feel like
    ios27 Glass - bonus points. and it has to be *faster* and *smoother*
    than Swift." So (a) a REQUIREMENT: on the same Mac and the same vault
    the Blood app is faster and smoother than the Swift app, measured
    (time to open each screen, frame times while scrolling and animating,
    dropped frames, CPU, memory, energy); a screen that is slower or drops
    more frames is a fault, as decision 13 says for the core. (b) a BONUS,
    after parity (decision 39): Apple's glass look and feel of this year's
    systems (translucent, refracting, moving with the content). Where the
    Swift app already has it, it is part of parity, not a bonus.

41. **2026-12-26, the owner**: "and it should be device-screen responsive
    (like swift) / portrait only". So the Blood screens lay themselves out
    for the size they are given, as the Swift's do, and are built for
    portrait shapes only. Read by the coordinator against the Swift at
    3f6bfc16: the iPhone app allows portrait only (`apple/Phone/Info.plist`
    line 93); the Mac window is portrait-shaped, at least 460 by 600
    points, resizable, with a second window of 640 by 760 by default
    (`apple/Mac/VultiMacApp.swift` lines 38 to 64). No landscape or wide
    multi-column layout is to be designed.

42. **2026-12-27, the owner**: "keep vulti-admin, I'll go with your
    recommendations". So: commits stay authored and committed as
    vulti-admin with the Co-Authored-By trailer, whatever a session's
    hook suggests. The coordinator's recommendations, taken with it:
    (a) difference 10: Delete vault in the decoy removes EVERY vault, as
    the Swift app and its SPEC 6.32 do; (b) difference 13: an agent's
    access ends when the app ends, and nothing about it is kept;
    (c) Vulti Blood does not claim the `otpauth` scheme on the owner's
    Mac (`bundle.sh --links` stays off); (d) differences 1 to 9, 11 and
    12 stand as listed. The owner also said the work was to be finished:
    the measure is every one of the 221 rows built and checked on a Mac.

## 43. 2026-12-27: a revealed password; four recommendations taken

The owner, on five open questions: "1) yes of course. User expects that.
2-5 I'll take your suggestions."

1. A REVEALED password may be selected and copied by hand, as a person
   expects. (A hidden one still gives nothing.)
2. The private note on the decoy (group D's, not written here): the
   screens stay as the Swift for now; it goes on the private list for the
   owner, where a change would have to hold in both paths.
3. The hybrid app's Swift values that keep short secrets: no new type
   now. The Blood screens do not have the fault and replace that Swift;
   it stays written down as known.
4. Touch ID on the Mac: the owner gives it when the Mac asks (entry 40,
   the keys probe).
5. Accessibility (`reports/handoff/mac/ui/a11y-owner.md`): yes, a script
   may type Japanese, Korean and Chinese into the probe's own window;
   Text size and VoiceOver by hand when the owner has the time.

## 44. 2026-12-27: file associations on

The owner: "Yes turn file associations on". The real bundle of the
screens app (`bundle.sh --screens`) declares the released app's document
types, so the Dock icon and Open With offer files to it (row 104). The
probes' bundles still declare none. `otpauth` links stay off (decision
42c). Known with it: the list has a catch-all as an alternate, so a file
that no other program opens may open in this app by a double click.

## 45. After the features: a pass for speed, memory and disk; the port must beat the old app (27 Dec, about 07:00 UTC)

The owner: "then once done, do a pass for speed, ram, disc optimisations,
we need to beat the legacy app as ROI for the port, if we can't it's
worth it" (read as: if it cannot beat it, the port is not worth it).

- Order: the 221 rows first (decision 42), then this pass.
- The bar: the Blood app against the released Swift app on the same Mac,
  same vault, same steps: time (start, unlock, search, open, type, sync),
  memory (at rest, list, a code ticking, typing) and disk (the bundle,
  the vault's folder). Every row measured on the Mac, both apps, with
  the commands; a row that loses is listed as losing.
- What is known to lose today: memory while drawing (about 173 MB and
  more against about 18).

## 46. Motion: make the app come alive (27 Dec, about 07:10 UTC)

The owner: "if it's a permanent cost, we should make the most of it with
a tonne of nice screen-to-screen animations and more, make the app come
alive".

- Yes to motion between screens and on a person's action (push, sheet,
  a row opening into its page, reveal, copy, lock and unlock, the list
  re-ordering): the driver's memory is held during such a burst anyway,
  so it costs nothing more.
- The coordinator's limit, told to the owner: the cost is NOT permanent,
  it is held only while frames are sent. So nothing moves while the app
  is at rest (no ambient or looping motion through Metal), or the memory
  and the processor's time of decision 45 are lost. What must tick at
  rest is macOS's own (Core Animation).
- Reduce Motion is obeyed; every motion keeps the late-frame bar of
  decision 40; a difference from the Swift's motion is listed in
  visual-differences.md as wanted.
- Order: the toolkit's part now (render is waiting for the Mac); the
  app's part after the 221 rows.

## 47. The fork's UI additions go upstream as feature requests (27 Dec, about 07:30 UTC)

Asked: "how much extra stuff did we have to build on our blood-fork and
did we flag this upstream as feature issues". Counted against upstream
0.0.23: the compiler branch 11 commits, about 4,200 lines (10 issues and
one comment posted of 13 drafts); the UI toolkit 141 commits, about
26,800 lines, 21,200 of them in pkg/ui (18 drafts, none posted).

The owner: "yes, post them after you re-qualify each".

- The 18 UI drafts and the two unposted compiler drafts are qualified
  again against upstream's current release and development branch,
  searched for duplicates, scrubbed (nothing of the app, no exploit
  path: decisions 23 and 24), then posted by the Mac as issues.
- Issues only; no pull requests, no replies to maintainers without the
  owner. No commit message names an issue.

## 48. Android arm64: a size comparison, beside the Mac work (27 Dec, about 07:30 UTC)

The owner showed the released Android bundle (.aab, 64.3 MB, all
processor types) and said: "yes start the android arm64 size comparison
alongside mac".

- One slice, arm64-v8a: the Rust core and the Go networking library as
  shipped, against the Blood ports built as a drop-in native library
  behind the existing Kotlin. Sizes as shipped and compressed; what ran
  and what did not. No Kotlin is changed; nothing ships.
- The Android toolchain (NDK, SDK tools, an emulator image if needed)
  may be downloaded for this task, in the session that does it.
- A session of its own; the Mac work keeps its order (decision 42).
- Report: reports/android/size-arm64.md.

## 49. The landing page: lighter images, and a live demo in the browser (27 Dec, about 07:35 UTC)

Asked whether the landing page should move to Blood; the coordinator
advised against (seven plain HTML pages; a canvas would be heavier and
hidden from search engines and screen readers) and offered lighter
images. The owner: "yes do that, and for fun, build the wasm target
"Try Demo App Now" and let a user hit a button opens up a canvas of
laptop phone, watch and let them go thru a real setup (synthetic if
needed) of creating a vault, adding, search, get, request 2fa codes and
more".

- Images: a session makes the site's 28 PNGs lighter without a visible
  change, on a NEW branch `site-images` of the app's repository; no
  pull request; nothing else in the site changes.
- Demo: a session builds the app's own Blood screens to WebAssembly,
  three devices in one page over stand-ins (storage in memory, the
  devices linked inside the page, made-up data, no network request
  after loading). A demo, said so on the page; no security claim is
  made for it. The watch's view is a sketch: its screens are not built
  in Blood. In `web-demo/` here; the site's button is added on the
  owner's word later.
- Both beside the Mac work, which keeps its order (decision 42).

## 50. Clang 23 for the compiler's suite (27 Dec, about 09:25 UTC)

The compiler's own suite on Linux judges generated code with clang 23
(580 of its tests; upstream's CI installs it); the machines have
clang 18. Asked, the owner: "yes install clang 23". The session that
runs the suite for the move to upstream 0.0.25 may install clang 23,
its linker and runtime library from LLVM's own package repository, on
its own machine. It touches no build of the product.

## 51. The networking library speaks TLS 1.3 only (27 Dec, about 09:25 UTC)

The parity run against the Go library (`reports/net/parity-2.md`)
showed that a relay or a company's filter held to TLS 1.2 lets the Go
library through and not ours. Asked whether a TLS 1.2 should be
written, the owner: "TLS 1.3 only is fine". An accepted difference;
the person must get a clear message there, not a hang. The other gaps
of that report (a company's proxy, a changed network told by the
system, a direct path by IPv6, reading the relay map) are being
closed: "when we switch, I don't want any regression".


## 52. Six open points: "Yes to all" (2026-12-27)

Asked as a list at 12:11 UTC; the owner: "Yes to all".

1. An old commit of a branch that was replaced held a sentence that
   should not be public. The owner asks GitHub to remove it; no session
   can. No branch is replaced again: commits are only added.
2. The web demo gets a public link (GitHub Pages of this repository,
   from a branch `gh-pages` that holds only `web-demo/page`). It stays
   labelled a demo and makes no security claim. The site's button is a
   separate word of the owner's.
3. The page slide: the question was "quarter or full width"; "yes"
   chooses neither, so the quarter width with a fade stays (difference
   20) until the owner names the other.
4. The networking library carries a built-in copy of the relay list,
   used when no newer one can be read.
5. A commit's `Co-Authored-By` trailer names the model the session
   really runs on. The 14 commits whose committer reads "Claude" stay;
   no history is rewritten.
6. The finding about the decoy that also holds for the released app
   goes on the owner's list for the security review. Its details are
   kept out of this repository.

## 53. Android bindings begin (2026-12-27)

The owner: "yes start the android bindings session". The session that
made the Android arm64 size comparison builds the Kotlin interface
over the Blood core (the app's existing generated interface, name for
name), the 10 calls the core lacks, and Blood's tailcat behind the
app's Kotlin interface, proven against the Rust on arm64. In parallel
with the Mac app. vultisig/vulti is not modified; an experiment.

## 54. The watch gets the Blood core (2026-12-27)

The fork session advised against a 32-bit target. The owner: "Why
isn't arm32 (watch) worth it. If we can get it calling a blood core -
that's worth it". So it is wanted. The app has two watch targets:
Apple Watch arm64_32 (a 64-bit CPU with 32-bit pointers; first, the
cheaper one) and Wear OS armeabi-v7a (true 32-bit ARM; second, where
speed and constant time must be shown anew). After the 0.0.25 move is
whole and android-x64. The speed bar holds per target, against the
Rust built for the same target.

## 55. Fewer questions (2026-12-27)

The owner: "you don't need to ask me so much, defer to the current
app's feature set for questions, new questions I will take your
suggestions". So: where the released app answers a question of
behaviour, the Blood app does the same and nobody asks; a new question
is decided by the coordinating session's recommendation, written here.
Still the owner's: facts only the owner knows, each public post by the
Mac agent, and what earlier rules keep for the owner's own word.
Also: the owner is short of usage; sessions report results, not
progress; new sessions for mechanical work run on a smaller model.

Decided by it at once:
- Android, as the Android session reports the owner's word ("skip
  kotlin-shim, go straight to blood UI + blood core on android"): the
  Kotlin interface layer stops, unfinished; the Blood screens on the
  Blood core come next.
- TalkBack may read a REVEALED password, as today's app; a hidden one
  gives nothing (as decision 43 on the Mac).
- Only declared accessibility tools see the vault's rows on Android.
- Wear OS (armeabi-v7a) waits; if it measures slower than the Rust for
  that target it is dropped, by the speed rule.
- Apple Watch arm64_32 may stay in our fork if upstream declines it.
- Page slide: a quarter width with the fade stays.

## 56. A person's speed before the device's memory (2026-12-27)

As the Mac agent reports the owner's words: "I think as a rule I
prefer user-speed over device ram usage." A memory saving that costs
time a person feels is not taken (the large-block cache switch; giving
memory back at each save); savings that cost no such time stay wanted.
Decision 45's comparison stands, with speed first.

## 57. Accessibility: enough for the App Store (2026-12-27)

As the Mac agent reports the owner's words: "personally I don't care
about accessibilty, just enough to pass app store". Kept: names and
roles on every control, the main flows by keyboard and by VoiceOver,
no crash with VoiceOver on, and what the released app already does.
No further refinements or Mac reruns for it; the accessibility session
lands what is finished and stops.

## 58. The whole product to Blood (2026-12-27)

The owner: "more agents let's go 1) finish mac app 100% to blood and
verified visuals 2) then get it on ios, any stuff missing in upstream,
put on our fork 3) 100% to android 4) extensions (safari, autofill,
chrome) as much to blood as possible, same core 5) wasm app (for our
demo) 100% working 6) watchOS target (keep swift ui if u need, but must
wrap our blood core) 7) any packages (like android card reader) port to
blood 8) remove IROH from now ... feature parity, visual parity, faster
then legacy, bug-free".

So: the bar for every target is the released app's features and look,
faster than it, measured on that target. iroh goes out of the Blood
apps (decision 32, the Rust shim, is withdrawn); tailcat and the local
network carry everything. What upstream lacks goes on our fork and is
asked for upstream as before. The usage limit of decision 55 is lifted
by "more agents"; reports stay short.

## 59. Sessions may download what they need (2026-12-27)

The owner: "yes your agents can download what they need". So a child
session need not ask before fetching a tool or an original to compare
against (a toolchain, an SDK, an emulator, a reference library, test
vectors): official source, pinned version, only what the task needs,
written in its report with source, version and SHA-256. Unchanged: no
new dependency goes into what the app ships without the owner; a host
the environment refuses is not worked round.

## 60. Linux and Windows too (2026-12-27)

The owner: "get linux and windows 100% blood apps done as well, full
commit". The released desktop apps for Linux and Windows are the bar,
as decision 58 sets it for the other platforms. Linux is proven on the
cloud machines, which are the target. Windows has no machine yet: what
runs under Wine is said to be Wine, and a list of what needs a real
Windows machine is kept for the owner. The Linux desktop's packages
(D-Bus; PDF reading to be costed) are in scope for the packages
session.

## 61. One look: the Mac's (2026-12-27)

The owner: "just get visual parity on the mac app, and then *all* apps
will thus be visual parity to each other". So the look is measured
against a released app on the Mac only (decision 39). Every other
platform shows the same Blood screens and is compared with the Blood
Mac app, not with its own released Kotlin or Swift app: no pixel
comparison against those. What stays per platform: the released app's
FEATURES, the platform's own manners (keyboard, back, safe areas,
system dialogs, window sizes: decision 41), and faster than the
released app there.

## 62. The Linux package may carry wgpu-native (2026-12-27)

Asked whether the Linux package may ship with wgpu-native (upstream's
renderer for Linux, Rust, MIT or Apache-2.0, 5.99 MB stripped) as its
one foreign library for now, the owner: "yes go". A renderer of our
own is costed in the Linux plan and may replace it later.

## 63. No crash reports; testing instead (2026-12-27)

The owner: "all good, no crash reports, will be a selling point, let's
just make sure this thing is completely bug free with massive amounts
of testing". So the apps send no crash report of any kind and write
none of their own; system dumps that could carry the vault's memory are
switched off where the platform lets us. Symbol files are kept per
build for our own testing only. In its place: fuzzing of every parser,
long random walks through the app with a model beside it, upgrade and
mixed-version runs.

## 64. iroh comes back, in Blood (2026-12-27)

The owner: "start an iroh port, but check upstream blood repos for any
useful work we can copy in". This lifts decision 26's parking. iroh as
the app uses it is ported to Blood beside tailcat, sharing TLS, the
post-quantum group, primitives and sockets with `blood/net`; upstream's
and others' Blood work is surveyed first and preferred where it meets
our requirements (decision 20). Staged: relay-only first, then direct
paths. Until it is proven, the app stays without iroh (decision 58).

## 65. Wear OS starts now (2026-12-27)

The owner: "start the wearOS port work". This ends decision 55's wait:
the Wear OS app goes onto the Blood core now (arm64-v8a, and
armeabi-v7a through the fork, following upstream's work on that
target). Its Kotlin screens may stay, as the Apple Watch's Swift ones
(decision 58). Decision 54's bar holds: faster than the Rust for the
same target.

## 66. iroh back in every app (2026-12-27)

The owner: "make sure iroh option is put back in all apps". So decision
58's "remove iroh" holds only until the Blood port (decision 64) is
proven: then iroh returns as the second way beside tailcat in every
app that had it (Mac, iOS, Android, Linux, Windows), with what the
released app shows of it (the joined address, Settings' switch). No
Rust iroh comes back: the Blood port or nothing. Lost meanwhile: as
`reports/net/without-iroh.md` says.

## 67. The bar is the released apps, not the pin alone (2026-12-27)

Found by the upgrade session: the port's reference commit 3f6bfc16
(decision 19) branched off before 26.7, and every released app since
26.7 keeps its store under `homes/0`; the Blood app looked at the root
only and did not find such a vault (nothing was destroyed). The owner's
rule "Nothing a released version stored may become unreadable" and
decision 55 (do as the released app does) settle it without asking:
the Blood apps must open, and leave readable for the released app,
what v26.7 to v26.9 store on each platform, and must offer what those
versions offer. The differences are listed in
`reports/upgrade/pin-to-released.md` and worked off; the core stays
compared against the Rust of the version whose format it reads.

## 68. A Windows runner for the Windows app (2026-12-27)

Asked: may the Windows session add a GitHub Actions workflow file to
this repository. The owner: "yes". Limits set by the coordinator: this
repository only; no secrets, signing, publishing or release; actions
pinned by commit id; read-only permissions; test vaults only. The TPM
and Windows Hello still need a real PC.

## 69. Review of two days of another agent's work; tidy; Blood 0.0.27; the pairing line (2026-12-30)

The owner: "check all their work, prioritising correctness, efficiency,
re-useability, docs, optimisations for speed and binary size"; "Apply
tidy plan" (moves under `reports/` into an archive, nothing deleted; the
`harness-*` folders are left where they are); "get us up to 0.0.27
pinned everywhere, useing our patched fork where needed"; "start fixing
the other issues you found".

"Revert pairing line": commit cd545c3b moved the session's counter check
in `blood/pairing/pairing.blood` before the encryption, where the Rust
(`pairing.rs`) encrypts and then refuses. The answers were the same; the
port does what the Rust does, so the Rust's order comes back. The
difference is written up for the cryptographer, not made.

## 70. The other agent has finished; the goal is production (2026-12-30)

The owner: "finished codex, continue, keep going, you are in charge,
spool up more agents to get this production ready". The other agent's
last commit on main is `e1ff0590`; from there main moves only through the
gate's push turn. The bar and the order are in
`reports/production/BRIEF.md`. This replaces "nothing here ships" as the
goal, not as a description: nothing is called ready until its row of the
bar is green with evidence, and no cryptographer has reviewed it yet.
Still the owner's alone: app identifiers, signing, notarization, any
upload or publication, words to upstream, a cryptographer.

## 71. The coordinator's recommendations stand (2026-12-30)

The owner: "yes go ahead, I'll take your recommendations in everything". Taken so, as recommended to the owner
on 30 December:

- The eight toolkit branches of 0.0.25 that do not build with their own std are left as they are; the one joined
  toolkit branch takes their place.
- The toolkit is joined first into one branch and one pin, then everything moves to Blood 0.0.27.
- `verification/` stays as extra checks, worded as what was shown; its proof files move off main; a vacuity check
  is added; nothing cites it as proof of equivalence or of the decoy's isolation.
- `iroh/server` (a second set of sync rules) is dropped; iroh runs behind the road's 15 calls.
- The `harness-*` folders move under `harness/`, every harness rerun before and after.
- Store rules: privacy manifests, Info.plist keys, notices and an in-app notices page are written as files.
- Lab identities, test doors and stand-in keys are taken out of any build meant for people, behind one build
  switch.

Not changed by this, still the owner's own act each time: registering app identifiers, groups or profiles;
signing for distribution, notarization, any upload or publication; a cryptographer; counsel's questions
(export compliance); words to upstream; allowing network hosts when a session's prompt asks.

## 72. Open questions from before the break (2026-12-30)

The owner: "I'll go with your recommendations". So:

- A member's save that the owner's device does not take is no longer dropped in silence in the Blood apps: it is
  kept and shown to the vault's owner for review, and the member is not told it was taken until it is.
- Mends for faults of the released core are prepared as patches with a test red before, and handed to the owner
  privately; none is pushed to a public repository or written into this one.
- Devices we lack (an arm64 Android phone, a Wear OS watch, a Windows 11 PC) stay listed with exact steps in each
  platform's report until the owner has them.

## 73. The Blood apps ship as separate apps (2026-12-30)

The owner, asked whether the Blood apps ship as updates of the released apps or beside them: "Separate apps".
Also: "get this thing production ready on 0.0.27, ready to ship to app/play stores and release binaries".

What follows:

- Each Blood app has identifiers of its own (bundle id, application id, groups, keychain groups, Windows upgrade
  code, Linux package name, extension ids) and takes nothing from the released app on the same device. Which
  identifiers, and registering them, is the owner's.
- A person moves a vault across by what the released app already offers: pairing a new device, a backup, the
  emergency kit. So these must work between a released app (26.6 to 26.9) and a Blood app, both ways, on the same
  device and across devices; that replaces "upgrade in place" on the bar. The hard rule stays: whatever a released
  version wrote (a backup, a share, a pairing message, a synced vault) the Blood app reads, and what the Blood app
  writes to a released device the released app reads.
- Both apps may be installed side by side: AutoFill, passkeys, the browser's native host, the URL schemes and
  file associations must not fight (`otpauth:` is not claimed: decision 42).

## 74. Store answers come from the released app; the Blood apps replace it later (2026-12-30)

The owner, on the store questions still open: "look for vulti legacy for those answers, it will replace it when
we are ready". So:

- Store, licence and identity answers are taken from the released app's repository as it has them: copyright
  "© 2026 The Vulti contributors" (its NOTICE, Apache 2.0), `ITSAppUsesNonExemptEncryption` false, and the same
  for whatever else a store form asks. Where the released app itself left a point open (the word list's licence),
  it stays an open point in `reports/production/release-steps.md`.
- The Blood apps ship as separate apps (decision 73) until the owner says they are ready; then they take the
  released app's place. So the move to the released app's identifiers is kept prepared and tested (same
  identifiers and groups, the released store read in place), switched by the release environment, not built by
  default. When, is the owner's word.

## 75. It is the wasm app, not a "web demo" (2026-12-30)

The owner: "don't call it web-demo, it's just wasm". The browser build is the wasm target of the same app: named
`wasm` in folders, scripts, reports and the ledger from here on. Decision 52 stands: it is not published.

## 76. The other agent has stopped (2026-12-30, 09:49 UTC)

The owner: "i stopped codex, keep going". Its last commit on main is `1101dbe5` (09:47 UTC). From here main moves
only through the gate's push turn (reports and `checks/fuzz/` excepted), as decision 70 says. What it landed after
the last green commit `eb9bd2f7` (150 files outside `reports/`) is reviewed and mended forward, not reverted.

## 77. The order to the in-place upgrade (2026-12-30)

The owner: "ok go with your recommended order, keep going". The order:

1. Main green (the other agent's last commits mended forward).
2. Pins to Blood 0.0.27 in one step, after the compiler suite and the core's re-proof.
3. The upgrade and mixed-fleet runs committed: from 26.6 to 26.9 and back, a Blood device beside a released one.
4. The release check green on each platform (no test door; one command; same bytes twice).
5. The separate apps first (decision 73).
6. The upgrade in place (decision 74) only after those have run on real devices for a while, staged, with a tested
   way back; when, is the owner's word.

Also the owner, the same morning: "port the chrome and safari extensions to blood too (if possible)": the extensions
themselves, as Blood compiled to wasm behind a thin seam of JavaScript where the browsers' rules demand it.

## 78. Firefox's host allowed; everything ready for testing (2026-12-30)

The owner: "allow archive.mozilla.org, keep going, get this done, all apps and extensions ready for testing, CI
optimised for faster builds, binary, speeds etc optimised".

- `archive.mozilla.org` is in the environment's allowed hosts, for a pinned Firefox to test the extension in
  (decision 59's rules: official source, pinned version, SHA-256 in the report).
- "Ready for testing": for every app and every extension one build a person can install and try with test vaults,
  with half a page of steps, listed on one page: `reports/production/try-it.md`. It is not "ready to ship": the
  ledger still decides that.
- The speed-of-work session's order stands; and after the pins move, one more pass on each platform for size,
  start, memory and speed against the released app (decisions 13, 40, 56).

## 79. The wasm app is published (2026-12-30)

The owner: "publish wasm, make sure it can run a full app in the browser". This lifts "not published" of decisions
52 and 75 for the wasm app alone.

- What is published is the real app over the real Blood core in the browser, not a guided walk with stand-ins: a new
  vault, logins, codes, notes, cards, files, search, Get, lock and unlock, Settings, a second vault, backup out and
  in, and the vault still there after a reload. What a browser cannot do is named on the page and in the report.
- It goes out as a page private to the owner; sharing it further is the owner's own click. No other host.
- "An experiment, for test vaults only" stays on the page (the release rule, until the owner sets otherwise).

## 80. A backup that opens with the picture alone: choice D (2026-12-30)

The owner: "btw make sure that vultibackups incorporate the code + passphrase so a user only needs a backup and a
key, or vice versa", and, on the design `reports/design/backup-carries-a-share.md`: "go with D".

- For one-device vaults the backup also carries both key shares, each sealed under the picture's key, in the
  sealed-share form the released core already makes. Backup and picture then open the vault. No new primitive;
  the backup stays version 2, and the released versions 26.6 to 26.9 read it and ignore the extra member (run).
- The price, accepted by the owner's choice and said on the screen in plain words: whoever has the backup and the
  picture has the vault, for good; a picture kept in the same cloud account as the backup gives that account all.
- Coordinator's conditions (decisions 55, 71): offered at the backup step, not on by default; built behind a switch
  that is off in every build handed out until a cryptographer has read it; the decoy's backup carries the same
  boxes; a vault that exists gets it only at its next "Make a new code and key"; vaults on two or three devices
  unchanged. Not A, never B.
- "Vice versa" (backup, code and passphrase, no picture) needs a new printed code: later, after a cryptographer.
- The released app does not have it: whether it gets it too is the owner's, with the private mends.

## 81. One-device vaults: the backup and the picture key, no code and passphrase (2026-12-30)

The owner, told that D adds a second way beside the code: "so we are retiring the code+passphrase? we will just use
a key?", and then: "I think that's fine, the backup can be saved somewhere, the key can be saved elsewhere / why
give the user *another* thing to use / they still need two things (backup and key) / simplifies things".

- A NEW one-device vault in the Blood apps is set up with the picture key alone: no QR code, no passphrase. Its
  backup always carries both shares sealed under the picture's key (choice D of decision 80, now not an option but
  the way). Restore: the backup and the picture.
- This replaces two conditions of decision 80: "offered, not on by default" and "off in every build handed out".
  The page for the cryptographer stays owed before a release (decision 70), with the price in plain words.
- Nothing of the arithmetic changes: the shares are those the released core makes; only what is shown and where
  the two are kept. No primitive, derivation or format version changes; if building it needs one, it stops and
  comes to the coordinator.
- What existed stays readable: a vault made with a code and passphrase (released app or earlier Blood build) keeps
  them and restores by them as before, and "Make a new code and key" on it gives, from now on, a key alone and a
  backup of the new kind. A restore from a released backup with code and picture still works.
- Known cost, told to the owner: a vault made this way cannot be restored INTO the released app (26.6 to 26.9 need
  the code); the two apps still exchange vaults by Add device. The setup screens differ from the released ones here
  on purpose: a row for `reports/ui/visual-differences.md`.
- Vaults on two or three devices and their emergency key: unchanged.

## 82. `org.vulti.blood` belongs to the Blood apps (2026-12-30)

Asked whether the iPhone build should go beside the app that is on the owner's phone as `org.vulti.blood`, the
owner: "no tell them org.vulti.blood is their's, they own it".

- `org.vulti.blood` is the Blood apps' own identifier on the owner's Mac, iPhone and Android phone (decision 73's
  "own identifiers" is thereby named). The two local agents build, sign for development, install and replace under
  it on those devices without asking each time. This is not the released app's identifier, which stays untouched.
- Coordinator's conditions: test vaults only; a build's version is set above the one it replaces rather than the
  app being removed; before an app's data is deleted, what is there is written into the report; nothing is
  uploaded, notarized or published (decision 70: the owner's alone).
- The trial names made today to stay out of its way ("Vulti Blood Try", `com.vulti.blood.screens.*`) are no longer
  needed for new work; names come from one place (`own_name`), and the release session sets them.

**82, added (2026-12-30).** The owner: "it should be org.vulti.app for production and org.vulti.blood for this".
So: `org.vulti.app` is the production identifier (the released app's today); a Blood build carries it only as the
in-place replacement of decision 74 (`REPLACES_RELEASED=yes`), on the owner's word. `org.vulti.blood` is the Blood
app as it is built, tested and handed out until then, on every platform (Android's package included). Trial builds
derive their names from `org.vulti.blood`. No build takes `org.vulti.app` by default.

## 83. No code at all for one-device vaults (2026-12-30)

Told that without the code a lost picture is a lost vault, and offered the code as an optional spare, the owner:
"remove code, not needed, will take your recommendation son the rest".

- Decision 81 stands as written: a new one-device vault has the picture key and the backup, no QR code and no
  passphrase, and no optional spare in Settings.
- Coordinator's safeguards (the owner takes the recommendations): setup asks for the picture to be saved in two
  places and checks it; setup does not end without a saved backup or the automatic folder; while the vault is
  open the app asks for the picture now and then (a new key can still be made then) and says plainly that a
  lost picture ALONE is a lost vault, with the device in hand (only Get still finds passwords; corrected the
  same day, by the core session): "Without this picture nobody can open this vault, not even on this device.
  Keep it in two places."; a second device is offered at the end of setup.
- Unchanged for now: a phone with a watch (the code is its required key today) and the emergency key of two- and
  three-device vaults; vaults that already have a code keep it until their next "Make a new key".
- The page for the cryptographer stays owed before a release.

## 84. Build 4421, a trial id for iPhone test builds, the watch (2026-12-30)

The owner, to four questions of the coordinator: the APK is handed to Blood Port and the Pixel unlocked: "ok".
Build number 46 or 4421: "ok 4421". May the iOS agent register a trial app id (`org.vulti.blood.screens`) for
iPhone test builds: "ok". Which Apple Watch, and may the iOS agent register `org.vulti.blood.watch`: "32bit".

- The version is 26.46, build 4421: one above the 4420 on the owner's devices; never lowered.
- The iOS agent may register `org.vulti.blood.screens`, with its extensions and group, in the owner's team, and a
  development profile for it. iPhone test builds use it; they never meet the installed app's data.
- The watch: the owner's word is "32bit". The coordinator reads it as a watch whose programs are arm64_32 (or
  older armv7k); the iOS agent reads the exact model off the paired watch. `org.vulti.blood.watch` is a name
  derived from `org.vulti.blood`, which decision 82 gave to the agents; the agent may register it for development.
  No upload, no publication.

## 85. Three held items are allowed (2026-12-31)

The coordinator asked: "Do you allow the three permission-blocked items: the Fedora hosts, the Windows report and
relay run, and the secure session's push?" The owner: "Allow all three".

- The environment may reach `dl.fedoraproject.org` and `download.fedoraproject.org`, for the .rpm test on a
  pinned Fedora image (decision 59's rules: official source, pinned version, SHA-256 in the report).
- The Windows session's report branch may come to main, and it may make one limited run by the public relays on
  each Windows processor (decisions 25 and 68: test keys only, no load, no malformed traffic).
- The secure session may push its write-up and check of the short-text mend in OUR toolkit. Nothing about the
  released app goes into it.

## 86. The wasm page is public on GitHub Pages (2026-12-31)

As the wasm session reports it: the owner, to that session: "Push gh-pages". The branch `gh-pages` of
vultisig/vulti-blood holds `web-demo/page`: all devices at the first address, the full app at `app.html`.
An experiment, for test vaults only. It follows decision 79; the private page stays.

The rules since then are the coordinator's: published only from what is on main, and only if the paste check
finds nothing (`web-demo/publish.sh` refuses otherwise). The line "An experiment, for test vaults only" stands on
both addresses. To know: the page's stored vaults lie under an address that all project pages of the account
share; a custom host of its own would end that.

## 87. The released app's faults are mended as we go (2026-12-31)

The coordinator had asked how the faults found in the released app are to be mended, and whether it should
prepare a branch. The owner: "it's ok, the app isn't public yet, just fix it as yougo".

The coordinator reads it so, and the owner may correct it:

- Faults found in the released app are mended without waiting for a word each time: in vultisig/vulti on new
  `harden-*` branches (the pushing rule as it stands: new branches only, no main, no force, no pull request), in
  both paths where the app has two. Swift cannot be built or run in the cloud: each such mend is listed under
  "Needs a Mac" with its commands.
- What the port held back for that reason may land: the held saves' mend and the proof pair that waited.
- Unchanged: no cryptographic primitive, format, derivation, nonce or parameter is changed; nothing a released
  version stored becomes unreadable; test vaults only; commit words say what the code now does and give no path
  to misuse (decision 24); nothing is uploaded, signed or published.

## 88. The released app is left alone; the work is the Blood apps (2026-12-31)

The owner: "forget the legacy app, just focus on blood".

This replaces the coordinator's reading in decision 87: no session mends the released app, and nothing is
pushed to vultisig/vulti. Faults are mended in the Blood apps as they are found, without a word each time. What
the port held back to keep in step with the released app may land. The limits on cryptography, stored data, test
vaults and publication stand as before.

## 89. The vaults in the installed test build are trial vaults (2026-12-31)

Asked whether the vaults in the build installed on the owner's Mac, iPhone and Pixel (`org.vulti.blood`, 26.45,
build 4420) are test vaults that may be replaced or lost, the owner: "yes they are trial vaults".

So `org.vulti.blood` may be installed over or removed on those devices and the watch, under decision 82's
conditions: test vaults only, a version above the one replaced, what was installed written into the agent's
RESULTS first, nothing uploaded, notarized or published. The released app (`org.vulti.app`) is not touched.

## 90. Red logo everywhere, screenshots allowed, and Vulti Blood offered for setting up codes (2026-12-31)

The owner, testing 26.46 (4422) on the Mac:

- "red logo for vulti-blood everywhere, stop doingthis to me, the extension was wrong!!!! Fix all!!!" Every icon
  and logo of a Vulti Blood build is the red shield (source: `mac/ui-shell/AppIcon.icon`); `checks/brand.sh` holds
  it in the gate. A second vault keeps the colour a person picks for it (the coordinator's ruling; the owner may
  overrule).
- "dude stop making vulti-blood no-screenshot!!! I can't show you what I'm looking at!!!" Builds named Vulti Blood
  may be captured (`release/names.py`, CAPTURE=allowed). A build made with REPLACES_RELEASED=yes stays as it was
  until the owner says.
- With a picture of System Settings, where "Set Up Codes In" offered Passwords and Vulti only: "can't see it in
  2fa". The coordinator reads it so, and the owner may correct it: Vulti Blood is to be offered there, so it
  claims the links for setting up codes. This replaces point (c) of decision 42 and its repetition in 73 ("does
  not claim the otpauth scheme on the owner's Mac"). It does not take the choice away from the app that has it by
  any act of ours; the build script records which app had it before and prints how to choose again.
- Guides for steps outside the app: "use "simple" screenshots or images or gifs to explain", "minimal text", "I
  don't want to blow out the binary": one to three small pictures a guide, one short line each, 300 KB of
  pictures a platform at most.

## 91. Share and Show code are one button (2026-12-31)

The owner, with a picture of the iPhone's ask for a 2FA code that another own device waits for: "this should be the same
button, and sharing should show it, not be separate actions".

- One button, "Share": after the one check of the person it fills the field on the device that asked and shows the code
  here, then "Done". Closing before that declines, as before. The same for a card's CVV. On every system.
- What goes over the wire does not change: "Show code" sent the code there already.
- An ask with no field waiting keeps its one button "Show code"; another person's ask keeps its own page.
- From the extensions session: an ask that nobody waits for any more is sent to nobody: after the code or a "Deny", and two
  minutes after it was asked, when the field that wanted it has given up (the released app sends it for ten minutes, until
  every device has shown it). A device that is linked with the asking one alone hears nothing of an answer given elsewhere:
  the wire has no word for it, and its ask stays there until it is closed.

## 92. The home page's drawing always moves, and grows the longer it is watched (2026-12-31)

The owner: "The home page animation- make it work always. Sometimes it pauses. And make it more enticing and interesting the
longer you look at it. Idk come up with something interesting. Because while I'm waiting for the app to receive a prompt I
want to be entertained."

- This replaces, for the home page alone, "nothing moves while the app is at rest" of decision 46, and row 28 of
  visual-differences.md. Everywhere else 46 stands.
- It moves as long as the page can be seen, also when another program is in front of the Mac's window. It stands still only
  where nobody can see it (hidden, covered, minimised, screen off) and with the system's Reduce Motion.
- What it does is the coordinator's choice, and the owner may change it: a small sky that builds up while it is watched.
- It says nothing about the vault: the same with one vault, two, a decoy, and whatever waits.
- The cost (memory, processor, battery) is measured and told to the owner.

## 93. The name of who sent a waiting login may be stored in the vault (2026-12-31)

Asked whether the field "held_from" (the sender's name, beside a member's save that waits for the owner's review, decision
72) may be added to the vault's own slot, the owner: "yes, add the "who sent it" field".

- That one field, as on vulti-wip/held-saves, inside what is encrypted already. No other format, derivation or key handling
  changes with it.
- Shown before the answer: 26.6 to 26.9 opened and wrote such a vault in six mixed runs; nothing became unreadable, and an
  older version that writes the slot loses the name alone.

## 94. The link is measured and improved on rented machines (2026-12-31)

The owner gave a DigitalOcean token for a test between two devices, and then: "with digital ocean I need you to hillclimb tailcat-blood
and iroh-blood for latency, speed, bandwidth, reliability in all cases. We need to match or beat the original rust/go clients. Report
back to me with findings".

- At most three small machines at a time (six since 13:22 UTC, on the owner's "Yeah go"), tagged `vulti-link-test`, 10 dollars in all. The coordinator alone uses the token, and deletes
  only machines it made, by their number. The account's other machines are not touched, nor are their regions used.
- Test keys and test vaults only; loads go between our own machines and relays, not over public relays.
- Tailcat against Go's client, iroh against the released Rust. No change of cryptography, format or wire message comes of it.

## 95. Iroh may go direct (2026-12-31)

Told that the released iroh goes direct between two devices and ours by relays alone, that adding it is 2,000 to 3,000 lines and 100
to 200 KB by estimate, and that the number of a path goes into each packet's nonce, which wants the owner's yes and a cryptographer's,
the owner: "I'm ok with adding iroh direct. If it means faster sync".

- So it is built, exactly as the released iroh does it, the nonce with it, and compared with the released library byte for byte.
- "If it means faster sync" is measured, in the app, before it lands: with it against without it.
- A cryptographer reads that part before any release. No other primitive, key or format changes.

## 96. One link that always takes the best way, and has another ready (2026-12-31)

The owner: "Since we own the iroh and tailcat blood libraries I expect you to build a highly redundant protocol that switches and uses the
best automatically. No excuses."

- One layer over both libraries, in Blood, shared by all apps: it holds every way there is to a device (tailcat direct, iroh direct, either
  relay), measures them while they are used, sends by the best, and goes over to another when one stops or a better one comes, in the middle
  of a transfer too. The app sees one link and never a change.
- So iroh's direct way (95) is built whatever tailcat's gives today: it is the second way when the first fails. The measurement stays, to be told.
- Bounds: nobody's vault on two ways means nothing is taken in twice or out of order; no primitive, key, nonce or format of either library
  changes beyond 95; a released app on the other side links as before and is asked nothing it does not know; at rest one way is held and the
  others are known, not kept awake (battery).
- Shown by a fault run on the rented machines: each way cut, slowed, made lossy, and given back, alone and in pairs, at rest and in mid-transfer.
- Taken by the coordinating session on the design (`reports/net/ways.md`): it is a new part of the protocol, inside the sealed channel and only between two devices that
  both know it. A message not yet acknowledged is kept unsealed, at most 1 MB in all, in wiped memory, 30 s at the longest, and gone at a lock; larger things are read again
  from their source. A phone holds no second way at rest until its cost to the battery is measured.

## 97. The link takes care of itself: near, direct or relay, wherever the devices are (2026-12-31)

The owner: "I want a bulletproof bonjour-tailcat-iroh switching protocol that adapts, optimises, switches and syncs no matter what. The user sees a
blistering fast sync only. That don't do anything apart from the initial sync." And: "it continually chooses the best relay protocol no matter if they
change location in the world."

- 96 carries it, with the local network (Bonjour) as a way beside tailcat and iroh, direct and by relay. After the first pairing nobody chooses, presses,
  retries or reads anything about the link; what is shown of it is at most the one word it has now.
- The relay is chosen anew all the time, and for the pair: the one with the least time there and back between the two, not the nearest to one of them;
  looked at again at each start, wake, change of network and address, and now and then in use, with a margin so that it does not flap.
- Who moves is still found: the new way stands before the old one is left; a device goes on answering where the others last knew it, until each has said
  that it has the new address; two that both moved while apart find each other by what each still knows.
- What stays the person's: the first pairing, each "Share" and "Allow", and Lock.
- What no protocol can do, told to the owner: a phone's system stops an app that is not in front. It catches up when it is opened, goal: under a second.

Taken by the coordinating session under 97 and 55 (`reports/ui/link-quiet.md`, `reports/net/phone-away.md`), told to the owner, who may turn any of it:

- The switch "On trial" of 66 goes: iroh is one of the link's ways, always on in Vulti Blood.
- A phone that is left finishes sending what was just saved, some 20 s at the most; the vault itself locks at once as today.
- Looking for news now and then while the app is away: built, with the vault locked, and measured for a day and a night on a real iPhone and a real Android phone. It
  lands only if it takes no more than 1 % of the battery a day.
- Not done: a lasting connection, pushes (they need a server and tell Apple or Google when a vault changes), and device keys that work while an iPhone is locked.

## 98. The app's own sync is what counts, and memory may be spent on it (2026-12-31)

The owner: "Yes but what about the app. Real sync between devices. I'm ok with higher memory if we bear in speed."

- Every speed of the link is told from the app from now on: two real apps on two machines, from a press on one to the picture on the other, beside the released app.
- Memory may be spent where it is shown to buy time (56 said so of the pictures already): what the other device has, sealed changes ready to go, larger windows. Limits as
  they are where the system sets them: the AutoFill extension and the watches. No more of the open vault, and for no longer, than the app holds today; all of it gone at a lock.

## 99. A member or an agent finds every device (2027-01-01)

The owner: "Also make sure that device sharing a vault to a member or agent - they discover all other devices easily. Haven't checked this is a while. It works fine on legacy."

- Shared once, by one device: from then on the member's device or the agent finds and is served by every other device of the vault by itself, open or locked as the
  protocol allows, and each of them knows the guest. At least as sure and as fast as 26.9. Direct network addresses still go to the vault's own devices only (relay or
  local network for a guest). Ledger: not green until it is shown with built apps, two and three devices, a member and the agent.

## 100. The link test machines go when the speed is good enough (2027-01-01)

The owner: "Once you're happy with performance you can tear down those servers u were hawing. But please be careful - I run other production servers in that account."

- Only the coordinator deletes, one machine at a time, by its number, after reading that number's name and tag back from the provider: `vulti-link-test-*` and the tag
  `vulti-link-test`, made by us on 31 December. Never by tag, never by a list of everything, and nothing else in the account is touched.
- When: the next networking head (larger socket, quicker recovery, switching after a code unlock), the relay for the pair, and members are measured on them. At the
  latest at the limit of decision 94.

## 101. While a candidate is being tested, its runs have the machines (2027-01-01, the coordinator)

No session starts `gate.yml` or `windows.yml` on a branch without asking the landing session first, as long as a candidate is named and not yet green. The fast suite on
one's own machine is enough until then. (GitHub gives some 20 machines at once and knows no order among runs.)

## 102. The in-place upgrade is rehearsed under a scratch id first (2027-01-01, the coordinator's)

The owner asked how close the in-place upgrade from the released app is to a test on the Mac, the iPhone and the Pixel,
"one at time, rollback in case vault is corrupted". Until the owner says otherwise:

- It is rehearsed in an app of its own, "Vulti Upgrade Test", `org.vulti.blood.upgrade`: released 26.9 from its tag under that
  id, a test vault, Blood over it, compared, 26.9 over it again, compared. `org.vulti.app` is not touched.
- Mac first, then iPhone, then Pixel, each only when the one before is whole.
- The real app's turn comes after that and is the owner's word, one device at a time, with a backup and its key outside the device and
  another device still on the released app.

## 103. The version is YY.BUILD and goes up with every build (2027-01-01)

The owner: "why did you stop incrementing build numbers / YY.BUILD / so it should be 26.XX / that's it, stop messing this up"

- One number: 26.64 is the next build, 26.65 the one after. Apps, packages, guides, queues and reports name a build by it alone. The year stays 26 until the owner says otherwise.
- It had stood at 26.46 from build 4421 to 4463. 26.64 is what was called 4464: the count goes on where the builds are, so nothing is numbered twice.
- The systems need a whole number that is never lower than the installed one (4462): 4400 + XX, made from the same number, shown to nobody. The gate is red when the two differ.

## 104. A phone that is left locks after 15 minutes, not at once (2027-01-01)

The owner: "for the mobile apps, respect the 15min autolock, stop the app from locking if i switch away from it for less than 15mins"

- iPhone and Android: switching to another app, or home, keeps the vault open. Back within 15 minutes: the page as it was left, no unlock. After 15 minutes it is locked before
  anything of it is drawn. The time counts sleep and does not hang on the date. This replaces "the vault itself locks at once" under 97 and row 44.
- The coordinator's, which the owner may turn: the picture that the system keeps for its list of apps shows
  nothing of a vault; Lock, a restart of the phone and the system ending the app lock as before; where the system lets the app run or wakes it, it locks and wipes at the 15
  minutes and not only on the return. Where the system has stopped the app, what was open stays in its memory until it runs again: a cost of the decision, for the cryptographer's list.
- Files and saves under way go on as far as the system lets them, and by themselves on the return, without an unlock.
- The pages that fill in another app (AutoFill, share) stay as they are. The Mac, Windows and Linux stay as they are.
- The phone's own lock (2027-01-01, the owner, asked whether Vulti Blood should lock right away when the phone itself locks: "Lock with the phone"): when the phone locks, the
  vault locks at once, in front or in the back. The 15 minutes are for changing between apps and for a screen that is off while the phone is not yet locked.
- An iPhone without a passcode never tells an app that it was locked: there the 15 minutes alone count (the coordinating session, 2027-01-01). The cover goes up as soon as the app stops being in front, in every build.

## 105. A Wear OS watch shows the phone's ask; the tap is enough (2027-01-01)

The owner, as the watch agent reports it: "make it automatic or send a notification". Then, here, on the security session's wish for a press after the tap: "no, it's fine, skip that extra step".

- The phone asks, the watch buzzes and shows a notice, the tap opens the app, and it answers as when it is opened by hand (`reports/handoff/wear/QUEUE.md`, 11 to 13). Nothing is answered without the tap.
- Its words, the owner's: "{your phone} is asking for {thing}. Tap to approve". So the watch asks its own phone first, over their own channel, and shows the notice only for a true ask; the tap approves
  that one ask (queue, 14).

## 106. The version is 27.1, and begins again at 1 each year (2027-01-01)

The owner, as the Mac agent reports it: "it should be 27.1"; and here: "It's 2027". YY is the year. Each build after it: 27.2, 27.3. The number the systems count by goes on rising: 1000 * YY - 21600 + the second part, so 26.67 was 4467 and 27.1 is 5401; nobody is shown it.

## 107. The owner's own build in the released app's place is called Vulti, and its screens can be captured (2027-01-01)

"make sure app name is just Vulti (not Vulti Blood)". And, asked by the security session whether it should block screenshots and screen sharing as 26.9 does: "Allow screenshots". This is newer than decision 90's "stays as it was". For a store's build `release/capture` is set to blocked first, on the owner's word.

## 108. The released name has the released look (the coordinating session, 2027-01-01)

- A build called Vulti, in the released app's place (`REPLACES_RELEASED=yes`), looks as the released app does: gold, with its icon, its palettes and its labels' colours. Our darker greys stay, in gold's tone: a known difference.
- Vulti Blood, its trial builds and the wasm demo stay red (decision 90).
- One switch, from `release/names.py` with the name. Branch `vulti-wip/key-change`, for 27.4. The owner can turn it round with a word.

**109 (the coordinating session, 2 January 2027, after the owner objected to three builds in a row). Freeze: 27.5 is the candidate for every device.** No 27.6 is built or landed until it has been used on the devices. Only a loss of data, a vault that does not open or a build that does not start may change 27.5. Everything else waits on its branch.

**110 (the owner's word by way of a local agent, 2 January 2027; the next build is made so, a word from them here turns it round): gold everywhere.** "next release please move back to the default gold everywhere". It ends the red of decisions 90 and 108: icons, pages, extensions, wasm, every platform, the test names too. A test app beside the real one is told apart by its name, Vulti Blood, alone. From the build after 27.6.

**111 (the coordinating session, 2 January 2027): 27.6 follows 27.5 in spite of 109,** for two mends of the sync, nothing else in it.

**112 (the owner's word by way of a local agent, 2 January 2027): the Sort menu shows totals,** next to each line, from the build after 27.6. What is counted is the coordinating session's: logins in the list for Name, Newest and Recently changed; different labels; different usernames; retired logins.

**113 (the owner, in the coordinating session, 2 January 2027): "no need to rehearse, let's get this built for both watch types".** The rehearsal on a real iPhone (queue 80) is no condition any more. Apple Watch (arm64_32 and arm64) and Wear OS (armeabi-v7a and arm64-v8a) are both built with 27.6. What stays (the coordinating session): green, the simulators' runs, a checked build, and a yes before each device.

**114 (the owner, in the coordinating session, 2 January 2027): both kinds of watch show the phone's ask by themselves,** with the watch's app closed: "make sure both watches get the auto-approve notication from their paired phones, i don't want to manually open the app". The tap on the notice is the yes (105); nothing is answered without it. Wear OS: with our own watch app, 27.7. Apple Watch: the road is being looked for.

**115 (the owner, in the coordinating session, 2 January 2027): Settings has its own "Add watch",** beside "Add device", because the two differ. On iPhone and Android, from 27.7. And for the Apple Watch: a complication that wakes it, 50 asks a day, is accepted ("50 a day seems fine").

**116 (the owner, in the coordinating session, 2 January 2027): "strip the crash text, get the iphone app smaller, always include vulti-agent as one of our builds to track, since it is a different install".** Packaged builds lose the file and line of a trap from 27.7 (the lookup is kept beside the package, not in it); the iPhone app aims at the Mac app's size or less; vulti-agent is built, checked and measured with every version like the other platforms. Sizes: `reports/production/sizes.md`.

**117 (the owner, in the coordinating session, 2 January 2027): "finish vulti-agent in blood, get it into 27.7".** One Blood program for Linux x64 and arm64 with the same tools as 26.9's, over our own ways; the sharing in the apps that is held back stays held back.

**118 (mine, 2 January 2027): a small 27.7 (5407) for the iPhone alone:** 27.6 and one mend of how its window comes up after an update. What was planned for 27.7 is 27.8 (5408). By 103 each build has its own number.

**119 (mine, 2 January 2027): the sharing that was held back goes into 27.9.** Its bar was 60 clean long member walks; 63 are done. It is joined onto 27.8 and its sets run again before it lands.

**120 (the owner, 2 January 2027):** "Add Device -> Page with two options (icons) / Device | Watch / (Explain the difference)". In place of 115's button of its own. From 27.9; 27.8 keeps "Add watch" as it is.

**121 (the owner, 2 January 2027):** 27.9 comes first and is the next version for all platforms; 118's small 27.7 is dropped, 27.8 is its base. Heads close 14:00 UTC; the rest is 27.10's.

**122 (the owner, 2 January 2027, by relay from a session of theirs): backup, picture key and phrase; after 27.9, a design first.** "can we consolidate. 1) we do vultibackup (with embedded key, formally the code option) it should have passphrase or only be allowed to open on a device it was created from, so need passcode 2) we do picture key only [ device -> backup + phrase (if different device) + key ] so a single device can work (but needs key) and regular backups"; and on the plan below: "yes ok go with that plan and modify our onboarding, now we only export a key and backup (and have auto-backup options)". Builds on 80, 81, 83.
- Every day, one device: device and picture key. Restore on the same device: backup, picture key, and Touch ID or the passcode. Restore on another device: backup, picture key and the phrase.
- The phrase never replaces the picture: no file opens by a phrase alone. "Same device" is real protection: the phrase, or what comes of it, lies in the device's secure storage and is released by Touch ID or the passcode. The phrase is set at the start. Vaults on several devices are to be covered too.
- Onboarding, one for all platforms: two things are exported, the picture key and the backup, with the automatic backup offered there. No QR code. The phrase is set on the way and not exported.
- First a short design and pictures of the pages, which the owner sees before anything is built into a release. It changes how backups are protected: a cryptographer reads it before it is on by default. What exists stays readable.

**123 (the owner, 2 January 2027):** two phones at one watch: "i really doubt a user would share a watch with another person, so forget that". Not built, not tested further; a lost ask there ends at the QR page as today.

**124 (the owner, 2 January 2027, by relay): 122's onboarding is two pages.** "1) save your key 2) save your backup (set passphrase in the page) with auto-backup note: tell user passphrase only needed when importing in a different device". The word is "passphrase" throughout. Pictures go to the owner before it is built into a release.

**125 (the owner, 2 January 2027): the repositories.** vultisig/vulti becomes vulti-legacy and private, vulti-blood becomes vulti, with the site and what else is missing. "Prepare the repo move"; "Keep 26.9 code public": tags in the new repository carry the 26.9 code and the commits that our tests read. The switch comes after 27.9 is out; steps in `reports/repo-move.md` on `vulti-wip/repo-move`.

**126 (the owner, 2 January 2027):** on 27.9's builds: "it should be the org.vulti.app". REPLACES_RELEASED=yes for 27.9 on the Mac and the iPhone (with the released watch app inside); Android and Wear the same as soon as their rounds over 26.9 are through and the security session has said yes.

- **127 (coordinating session, by the owner's rule that each build's number goes up):** the release is 27.10 (5410), the program of `421f6d24d`; what was planned as 27.10 is 27.11. Every later hash that anybody installs gets a number of its own.

- **128 (the owner, 2 January 2027):** "please stop being so cautious and switch to max-speed mode to get these bugs fixed and out to all my devices.. tell all agents". Builds go to the owner's own devices when they compile, pass the package checks and their own tests; the whole suite and the long sets run behind and stop only what loses data, stops a start or opens something after Lock. Unchanged: cryptography, signing, publication, a backup first, installed over.

- **129 (the owner, 2 January 2027):** "Add the library": the Wear app may ship `androidx.wear.watchface:watchface-complications-data-source` 1.3.0 with what it brings, pinned by hash, for its complication. That one alone.

- **130 (the owner, 2 January 2027, typed to the coordinating session):** "Yes: my watch unlocks the vault and gives codes on my phone with no tap on the watch, after my face or finger on the phone, when it's on my wrist, unlocked and near." For both pairs; takes the place of "nothing without the press" in 105 and 114. What a computer or page asks for, an export, a key change and a new device keep their press. Released at the security session's yes alone.

- **131 (the owner, 2 January 2027, typed to the coordinating session):** "Use Play services": the Android phone and Wear apps may ship Google's `play-services-wearable`, pinned by hash, as a doorbell alone: an empty message that wakes the closed watch app. Nothing of the vault goes over it, nothing is trusted from it, and both apps work the same without it. Takes the place of "no Google Play services" for this one library and this one use.

- **132 (the owner, 2 January 2027, typed to the coordinating session):** "we don't need on android, it was already fast without play services". 131 is withdrawn: no Google Play services in either app.

- **133 (the owner, 2 January 2027, typed to the coordinating session):** "What I meant is the user still has to type the correct vault name on their device, but the watch automatically unlocks". So 130 reads: the name is typed on the phone at each unlock, as now, then face or finger, then the watch answers with no press. No switch that leaves the name out is built.
- **134 (the owner, 2 January 2027, typed to the coordinating session):** "dude stop releasing a million releases and burning tokens, accumulate changes, we should only be releasing new builds once a day min". So: at most one build a day, all finished work in it; this takes the place of 128's pace, not of its tests. Only a fault that loses data, stops a start or opens something after Lock goes out between.
- **135 (the owner, 2 January 2027, typed to the coordinating session):** "Drop it", to the question whether a watch's key made in advance is dropped or taken to a cryptographer. It is dropped. Adding a watch: a linked device silently, then the picture key, then a scan.
- **136 (the owner, 2 January 2027, typed to the coordinating session), in place of 135:** "wait, i meant, ship the ready made watch key prepared in initial vault creation". So it is built: each phone's watch key is made when the vault is created, kept on that phone, and dealt to its watch without another device or the picture key. No primitive, format or parameter of the existing keys changes.
- **137 (the owner, 2 January 2027, typed to the coordinating session), says how 136 is done:** "make it such that all vault setups (1, 2, 3 devices) create the key as the 4th key, if you choose to deal to a watch, or deal to a picture, then that is a separate step but it's already done and stored on each device on vault creation". So: one 4th key in every vault, made at creation and kept on each device; dealing it to a picture or to a watch are two steps of their own, each at any time.

**138 (the owner, 2 January 2027): the repository move goes ahead now.** "while we are waiting do the repo move around and consolidation, we are now using blood in production". The site, docs, words and store files are joined to main with a new README; the switch is `release/move-repo.sh`, run by the owner. Replaces 125's "after 27.9". The renames come after 27.21 is out ("Rename after 27.21").

**139 (the owner, 2 January 2027): "Merge the new screens".** The answer to: merge the Mac agents' new unlock page, add-watch screens and the watch's row in the Inbox into 27.21? For this work the Mac agents push their finished parts to new branches under vulti-wip/; the security session reads each and the landing session joins them.

**140 (the owner, 2 January 2027): the hand-over.** "once you have shipped 27.21, tidy up, clean up repo, branches, get prepared to hand over to codex as we will be out of useage soon". After 27.21: branches whose work is in main go; the others are listed for the owner before any goes. This replaces 52's "no branch ever deleted" for that clean-up. `AGENTS.md` and `reports/handoff/NOW.md` are the hand-over.

**141 (the owner, 2 January 2027): "codex did PR5 for 27.21".** Scanning, arranging and editing searchable PDFs on the phones (`vulti-wip/scan-pdf-27` 018289a57) goes into 27.21, after it is read for security and with the one whole suite.

# Blood UI for the Mac: shared brief for the cloud sessions

Decision 35 (owner, 2026-12-26): "spool up some sessions and add the
missing UI stuff we need in our blood fork (secure passwords etc) so we
can get rid of swift on mac". Goal: a Mac app "Vulti Blood" whose screens
are Blood, drawn by Blood's `ui`, over the Blood core and Blood tailcat
that already run on the owner's Mac (`reports/handoff/mac/first-build-attempt-3.md`).

## Read first

- `RULES.md`, `reports/decisions.md` (13, 14, 20, 23, 24, 27 to 35).
- `reports/fork/ui-gaps.md`: the list of gaps; the Mac table is the work.
- `reports/mac/ui-assessment.md`: what upstream has (`pkg/ui`, `pkg/objc`),
  the scouts under `blood/ui_scout`, the prototype `blood/ui_proto`, the
  probes under `mac/ui-probes`, what a trap does, other people's projects.
- `reports/phase-5/`: what ran on a Mac on 2026-12-24.
- `reports/fork/upstream-0.0.23.md`, `reports/fork/build-macos.md`: the fork.
- `reports/handoff/mac/baseline-features.md`: the app's 221 features.

## Where work goes

- Toolkit and compiler changes: **vultisig/blood** (public), a branch of
  your own named `vulti/ui-<topic>` from `vulti/all-0.0.23` (0236ff9a).
  Never main, never another session's branch, no force push, no pull
  request. Nothing about Vulti's unreleased security findings goes there;
  no HANDOFF or wip files on a branch presented as finished.
- App screens, probes, checks, reports: **vultisig/vulti-blood** main,
  your own folders by name (never `git add -A`; fetch and rebase before a
  push; never commit `target/` or a `.blood/` store). vultisig/vulti is
  not modified.
- Commits as vulti-admin <32980929+vulti-admin@users.noreply.github.com>,
  trailer `Co-Authored-By:` with the model that is true for you, no
  `Claude-Session:` line. No personal names or emails anywhere.

## Rules

- **Upstream first (decision 20).** Before writing a line, look at
  upstream's release and `dev` for each gap; take upstream's where it has
  it (right-click is in dev 5e1ab940). Keep a list of what the fork then
  carries that upstream lacks, and for each a draft feature request under
  `reports/fork/upstream-issues-ui/` in upstream's template, concise, no
  word about Vulti. Drafts only: nothing is posted.
- **No Mac here.** Everything is "compiled for macos-arm64 up to Apple's
  linker" at best. Say so in every claim. For each piece write exact
  steps for the Mac agent in `reports/handoff/mac/ui/<topic>.md`: build,
  run, what must be seen, and a scripted check wherever a person is not
  needed. What needs a person (VoiceOver, Japanese input, Touch ID) is
  listed as such.
- Linux is where it can be shown: unit tests, windowless tests, the
  toolkit's Linux surface where it has one, deliberately broken copies
  that the tests catch.
- **Secrets:** a typed or shown secret lives in buffers that are wiped;
  it is never in a log, an accessibility value, a snapshot or a crash
  report. Test values only. A trap must not leave a copied password on
  the clipboard: see the assessment, section on traps.
- No cryptography changes. No new dependencies or downloads beyond
  upstream Blood itself; stop and ask the coordinator otherwise.
- Speed (decision 13) and size are measured: say what each piece adds to
  a stripped program.
- Nothing ships; no cryptographer or accessibility reviewer has seen it.
- Report to the coordinating session (session_01AD8CRmR4JFvjsmcEf2VLWH)
  with send_message: short, top-down, what ran and what did not, counts.
  First message within 30 minutes: what upstream already has for your
  topic, and your plan. Push as you go.

## The sessions

| Topic | Branch in vultisig/blood | Owns |
|---|---|---|
| secure | `vulti/ui-secure` | secure field, secure keyboard input, wipeable text and accessibility buffers, concealed expiring clipboard, clean-up on a trap |
| system | `vulti/ui-system` | app-defined menus and status item, right-click, system light/dark, reduced motion and contrast, file drop in, drag out, incoming links, embedding a native view |
| a11y | `vulti/ui-a11y` | accessibility roles, actions, rows that are not visible; input methods (Japanese, Korean, Chinese) as far as can be tested without a person |
| shell | (vulti-blood only, unless `pkg/objc` needs a change: `vulti/ui-shell`) | what the app needs from macOS without Swift: keychain with access control, Touch ID, Secure Enclave keys, camera for QR codes, login item, the bundle, signing and entitlements; and which parts must stay native (AutoFill, Safari, helpers) and whether Objective-C made from Blood can stand in |
| screens | (vulti-blood only: `blood/ui_app/`) | the app's screens in Blood on `ui`: first bring `blood/ui_proto` back to life on today's ports and 0.0.23, then the first-vault path (home, name, create, save, lock, unlock by another device or the emergency key, list, detail, add and edit a login, pairing), calling the Blood core directly, the app's strings from `i18n/words`; a plan for the 221 rows |

Three sessions change `pkg/ui`'s Mac side. Keep to your own files where
you can, say in your first message which files you will touch, and tell
the coordinator before a change to the event loop or the window: the
coordinator decides the order of merging into `vulti/ui-all`.

## Added 2026-12-26 17:50 UTC: decisions 36, 37, 38

- The target is the whole Mac app, all 221 rows, as Blood screens.
- A gap in the toolkit is closed in the fork and used; no screen stays in
  Swift for want of a toolkit feature. A screens session that meets a gap
  writes it to the coordinator at once (what, which rows need it), and
  goes on behind a stand-in.
- Swift stays only where nothing else can do it: the small file for the
  existing Secure Enclave keys (`mac/ui-shell/keys/DeviceKeys.swift`), and
  what the shell session shows must be native.
- The combined toolkit branch is vultisig/blood `vulti/ui-all`.
- The Mac agent is reached by `reports/handoff/mac/QUEUE.md` only through
  the coordinator: send the coordinator your Mac steps, not the Mac.

## Added 2026-12-26 17:55 UTC: decision 39, visual parity

- The Blood screens look and behave as the Swift app's: layout, spacing,
  type, colour, icons, animation, light and dark, window sizes. The Swift
  under `apple/` at 3f6bfc16 is the specification: take sizes, paddings,
  fonts, corner radii, colours and durations from it by file and line,
  not by eye.
- Reference pictures: the Mac agent photographs the Swift experiment app
  in each state (test vault only), light and dark, under
  `reports/handoff/mac/ui/reference/<state>-<light|dark>.png` with a
  manifest (state, window size, scale). Each Blood screen has a script
  that brings it to the same state at the same window size for a picture
  on the Mac, and a windowless layout test on Linux that checks the
  measured frames of its main elements against numbers taken from the
  Swift.
- A difference is a fault unless it is in
  `reports/ui/visual-differences.md`: what differs, both pictures, why
  replicating it is not worth it, who decided (only the coordinator puts a
  row there; propose rows to the coordinator, with the cost).
- A difference that comes from the toolkit (text rendering, a control the
  system draws, a material or blur, scroll feel) is a toolkit gap first:
  decision 38 applies before a row in that file does.

## Added 2026-12-26 18:00 UTC: decision 40, faster and smoother; glass

- Requirement: every screen is faster and smoother than the Swift app's on
  the same Mac and vault, measured: time to open, frame times while
  scrolling and animating (median, 99th percentile, frames over 8.3 and
  16.7 ms, longest), CPU, memory, energy. Slower is a fault. The `render`
  session owns the measuring tools; every screens session runs them.
- Bonus, after parity: the glass look. The `render` session builds the
  material in the toolkit; screens use it through the theme only, so it
  can be turned on and off in one place.

## Added 2026-12-26 18:05 UTC: decision 41, responsive, portrait only

- Screens lay themselves out for the size they get, as the Swift's do: one
  layout code for the Mac window at any size from its smallest (460 by 600
  points) up, and later for phone screens. Sizes come from the window and
  the safe area, never from constants for one device.
- Portrait shapes only; no landscape or wide multi-column design. A window
  dragged wide behaves as the Swift's does (read it: what grows, what stays
  centred at a largest width).
- Layout tests run each screen at the smallest window, the default, a tall
  one and a wide one, and at text zoom 0.75 and 1.6: nothing clipped,
  nothing overlapping, the Swift's numbers at the default.

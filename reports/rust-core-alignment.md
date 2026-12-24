# Rust-core alignment: full scope

2026-12-24. A plan with measurements; no code was changed. It replaces
`rust-logic-first-step.md` (kept as it is; corrections at the end).

App line counts are from branch `harden-apps` at `0b6c407`: `wc -l`, then
code only (no blank or comment lines) where two numbers are given. Lines
marked "est." are estimates. Times are not estimated.

## 1. In short

- Kotlin is already one copy for Android, Wear OS, Windows and Linux. So
  most logic exists twice (Swift, Kotlin), and the core makes it once.
- What can move without touching the sync protocol is about 6,800 lines
  of Swift and Kotlin (waves 1 and 2). It becomes about 3,900 lines of
  Rust and 1,500 lines left or added in the apps: about 1,400 fewer
  hand-written lines (est., plus or minus 700).
- Generated binding code grows by about 8,000 lines (est.), so the
  repository as a whole gets larger. The gain is one implementation of
  each rule, not a smaller repository.
- The large block is pairing, sync, asks and storage: about 34,000 lines
  in the two languages (wave 3). It is also the riskiest. It is not
  promised here; section 7 says how to approach it.
- The SSH agent's protocol is already in Rust only. Nothing to do there.
- The agent's password-change rules (MCP and rotation) are the best
  second move: about 2,400 lines, near-identical twins, guarding secrets.
- One security question needs an answer first: an agent can move a login
  to another site and then have its password filled there (section 3, S1).

### Totals

| Wave | What | Swift now | Kotlin now | Rust after (est.) | Left or added in apps (est.) | Net (est.) |
|---|---|---|---|---|---|---|
| 1 | Site rules, password import, list model | 1,143 | 980 | 1,500 | 520 | -100 |
| 2a | Agent tools: MCP and rotation | 1,346 | 1,052 | 1,250 | 470 | -680 |
| 2b | Small rules (section 5) | 774 | 698 | 750 | 350 | -370 |
| 2c | Browser requests | 251 | 208 | 300 | 160 | 0 |
| 2d | Mac helper programs, replaced by `vulti-relay` | 336 | 0 | 120 | 0 | -220 |
| | **Waves 1 and 2** | **3,850** | **2,938** | **3,920** | **1,500** | **about -1,400** |
| 3 | Pairing, sync, asks, storage, sessions | about 16,500 | about 17,400 | not estimated | not estimated | |

Rust figures include the thin binding files and comments, not tests.

Wave 1 on its own saves almost no lines. It is worth doing because the
two apps still answer differently, and because it sets the pattern.

Generated code today is 38,283 lines (Swift, Kotlin) for 337 items (167
functions, 100 methods, 62 records, 8 enums): about 114 lines an item.
Waves 1 and 2 add about 70 items.

Implementations of each rule, before and after:

| Rule | Today | After |
|---|---|---|
| What site an address belongs to | Swift, Kotlin, two readers in Rust, a partial list in the extension | 1 (Rust), plus the extension's first-pass filter |
| Password import, list order, search | 2 | 1 |
| Agent grants, fills, commits | 2 | 1 |
| Browser requests | 2 (and 3 request types in the dev-only host) | 1 (and the dev-only host) |
| Random-character passwords | 3 (Swift, desktop, `vulti-agent`) | 1 |
| SSH agent protocol | 1 (Rust) | 1 |

## 2. Order of work

Each step ships on its own. "Proof" is section 8's list.

| # | Step | Blocked by | What users notice |
|---|---|---|---|
| a | Review and merge the hardening branches | Review. `harden-quick`, `harden-apps` and `harden-extension-site` were not yet in `integrate-hardening` when I looked; the shared-hosting rule in `harden-quick` was uncommitted and still changing | "acme.okta.com and other.okta.com are separate sites" (12 domains) |
| b | `sites.rs`: one site rule | (a), decision 3 | Nothing, except odd addresses such as `bank.com:abc` refused everywhere |
| c | `password_import.rs` | (b) | Nothing: the apps agree on every case tested |
| d | `list_model.rs` | (b), decisions 1, 2, 4, 5, and a timing on a real phone | One order and one search on all devices |
| e | Password fitting and random characters into `genpass.rs` | (a). A cryptographer's glance: it draws passwords | Nothing |
| f | `agent_tools.rs`: MCP and rotation | (b), (e), S1 | Nothing, or a new question when an agent moves a login |
| g | Mac helpers replaced by `vulti-relay` | Signing and peer check tested on a signed build | Nothing |
| h | Browser requests | (b), (f), extension-site merged | Login page kept on Windows and Linux too (see 6.4) |
| i | The other small rules, one at a time | (b) for some | Card scan reads the same digits everywhere |
| j | Pilot of wave 3: `vulti-agent` in Rust | Decisions 8 and 9 | A smaller download with no Java |

(c) and (e) are independent of each other, and so are (g) and (i).

Rollback is the same for all: the app's old code stays behind a switch
for one release, and the old path is restored by flipping it. No step
changes a stored or sent format, so going back loses nothing.

## 3. Decisions

Each can be answered in one line.

| # | Question | Recommendation | Blocks | Cost of each choice |
|---|---|---|---|---|
| S1 | May an agent move a login to another site and fill the password there without asking you? | No: ask in the app before the first fill on a site the login did not have when you allowed it | f | Asking: one extra tap when a site moved. Not asking: a tricked agent can send a password to a site it picks |
| 1 | File and folder order: the system's language order (Apple today) or one fixed order (Kotlin today)? | One fixed order | d | Fixed: "École" sorts after "Taxes" on Apple devices. Language order: a new crate (`icu_collator`; none is in `Cargo.lock`), larger apps, still not identical to Apple's |
| 2 | Are two usernames that only look alike (é as one or two code points) the same login? | No, as on Kotlin | d | Strict: an Apple device may add a second login in a rare case. Loose: needs a normalisation crate, and a site may treat them as two accounts |
| 3 | Accept hosts typed in Unicode (`bücher.de`)? | Not now: keep requiring `xn--` | b (only as a "not now") | Later: the `idna` crate, not in `Cargo.lock`. Browsers already send `xn--`, so only typed and imported addresses are affected |
| 4 | Search by visible character (Apple) or by code point? | Code point | d | A thumbs-up finds every skin tone. By character needs a segmentation crate |
| 5 | A title starting with an invisible space: under "#" or its letter? | Its letter | d | None either way |
| 6 | Should the extension run the Rust itself (WebAssembly)? | No: it asks the app, as `harden-extension-site` does | b | WebAssembly: there is no such build today, a larger extension, and a second public-suffix list to keep in step with the app |
| 7 | Do the watch apps take the shared logic? | Nothing new: they use the co-signing part only | none | Measure that the new code does not grow the watch library |
| 8 | Replace `vulti-agent` (Java) with a Rust program? | Yes, as the pilot for wave 3, after step f | j | See 6.5: it first needs a Rust sync engine for a member |
| 9 | May the Rust `vulti-agent` use iroh only? | No: keep tailcat too while iroh is on trial | j | iroh only: one file, but owners who turned iroh off cannot be reached |

### S1 in detail

Read in the code, not run. `vulti_set_site` changes an allowed login's
site to any address the agent gives and keeps the password (the Swift
test says so: "the password stays"). `vulti_start_rotation` then takes
the login's site as it is now, and an armed "login" fill puts the current
password into a page on that site. `AgentRotation.swift:658` and `:726`,
`AgentRotations.kt:343` and `:547`.

`docs/SPEC.md` 6.22 already says an agent able to inspect the page may
read what is filled there. This is a different case: a page the agent
reads could tell it to move the login, and the password then goes to a
site of that page's choosing. The code comments say alternate sites are
"the user's list, which no agent tool can change"; the main site has no
such guard.

Suggested rule: the grant remembers each login's sites as they were when
allowed. A fill on any other site waits for the user's yes in the app.
`vulti_check_signin` needs the same rule. This does not have to wait for
Rust, but it should be settled before the rule is written once and for all.

## 4. Steps b, c and d in detail

### 4.1 `sites.rs`

**What has to become one.** The same question, "which site is this?", is
answered in these places:

| Where | Functions |
|---|---|
| Rust `quick.rs` (`harden-quick`) | `normalize_host`, `SHARED_HOSTING`, `ends_in_number`, `ipv4`, `ipv4_number`, `site_name`, and `released_site` (new, uncommitted) |
| Rust `login_page.rs` (`harden-login_page`) | its own `ends_in_number`, `ipv4`, `number` |
| Rust, others | `activity::site_key`, `vault::clean_alt_hosts` (both call `normalize_host`) |
| Swift | `enum Sites` with its cache, `QuickTier.swift` 1136-1307 (172 lines, 101 code); `EntryList.rootKey` |
| Kotlin | `Sites` in `PasswordImport.kt` (42 lines); `withoutWww`, `shownSite`, `rootName`, `rootSiteKey` in `ListModel.kt`; `siteToHost`, `getQuery`, `sharedAddress`, `isBareName`, `fullSite`, `siteKey` in `Quick.kt` |
| Extension (`harden-extension-site`) | `SHARED_SITES` (25 domains) and `mayShareSite`, a first-pass filter; the answer itself comes from the app (`agent-sites`) |

**`harden-quick` is the version to keep.** `login_page.rs` must drop its
own number reader and call `sites::{ends_in_number, ipv4}`: it reads into
32 bits, so `a.0xfffffffff` overflows and is taken for a name, while
browsers refuse it.

**Measured: Swift and Kotlin differ on typed addresses.** I ran the real
`Sites.clean` and `siteToHost` on 130,096 addresses, then passed each
answer to `harden-quick`'s `normalize_host` as it stood today.

| Result | Cases |
|---|---|
| Same site, or both refuse | 121,574 |
| Only Kotlin accepts | 3,921 |
| Only Swift accepts | 4,601 |
| **Both accept, different site** | **0** |

So one side may refuse an address the other takes, but neither ever sends
a login to a different site. The causes, with examples:

- `bank.com..`: Kotlin drops every trailing dot, Swift leaves them and
  the core now refuses.
- `bank.com:abc`: Kotlin drops anything after one colon, Swift only digits.
- `[::1`: Kotlin adds the missing bracket.
- An invisible space (U+200B, U+FEFF) at either end: Swift trims it,
  Kotlin does not.

The set is weighted to odd input; the counts say nothing about how often
this happens. No existing harness covers it. My run is in
`/private/tmp/claude-501/s/599319929471/scratchpad/scope/hosts`, which a
reboot can clear; it should become the harness for this step.

**The rule to write.** Trim with the import's list of spaces; drop the
scheme; cut at the first `/`, `?` or `#`; keep what follows the last `@`;
drop a port only when it is digits; lower case; then `normalize_host`.
Refuse the rest.

*Stored data.* An older Apple version could store `bank.com..`; the old
`normalize_host` accepted it and the new one does not. Reading a stored
host should therefore trim all trailing dots before asking. Add a test
with a stored `bank.com..` before merging `harden-quick`.

**Module.** `crates/vulti-core/src/sites.rs`:

- Moved from `quick.rs`, unchanged: `normalize_host`, `SHARED_HOSTING`,
  `released_site`, `ends_in_number`, `ipv4`, `ipv4_number`, `site_name`.
  `quick.rs` re-exports `normalize_host`, so no caller changes.
- New: `is_space`, `trim`, `lower`, `fold`, `clean`, `typed_host`,
  `without_www`, `shown`, `root_key`, `root_name`, `is_bare_name`,
  `full_site`, `query`, `shared_address`.

**Interface.** `crates/vulti-ffi/src/sites.rs`, beside `health.rs`:

```rust
#[uniffi::export] pub fn site_clean(input: String) -> String;                 // Sites.clean
#[uniffi::export] pub fn site_typed_host(input: String) -> Option<String>;    // siteToHost: the whole host, if valid
#[uniffi::export] pub fn site_lookup(input: String) -> Option<String>;        // Sites.lookupHost: its site
#[uniffi::export] pub fn site_stored(input: String) -> String;                // Sites.site: clean, no "www."
#[uniffi::export] pub fn site_shown(host: String) -> String;                  // Sites.shown / shownSite
#[uniffi::export] pub fn site_root_name(host: String) -> String;
#[uniffi::export] pub fn site_query(input: String) -> Option<String>;         // getQuery
#[uniffi::export] pub fn site_from_text(text: String) -> Option<String>;      // sharedAddress
#[uniffi::export] pub fn sites_of(hosts: Vec<String>) -> Vec<Option<String>>; // agent-sites, at most 64
// normalize_host stays as it is
```

`rootKey`, `isBareName`, `fullSite` and `withoutWww` are one-liners over
these and can stay in the wrappers until step d.

**Call sites.** Keep `Sites` (Swift) and the Kotlin function names as thin
wrappers, so call sites do not change in this step. Keep the per-host
cache in both wrappers: the list asks for every row.

- Swift, outside the harness: `lookupHost` 48, `clean` 22, `shown` 20,
  `fold` 19, `trim` 18, `has` 7, `lower` 6, `loginKey` 5, others 3 or
  fewer, in 22 files. `normalizeHost` is also called directly in 6 files.
- Kotlin, words found including imports and definitions: `siteToHost` 63,
  `shownSite` 54, `siteKey` 32, `Sites.fold` 17, `Sites.trim` 13,
  `getQuery` 9, `fullSite` 9, `withoutWww` 9, `rootSiteKey` 8.
- Review as security code, not as a refactor: Swift `BrowserService`,
  both AutoFill extensions, `PasskeyList`, `AgentRotation`, `CodeAsks`;
  Kotlin `WebAuthn`, `AutofillPolicy`, `AppLinks`, `Passkeys`, and the
  browser part of `DesktopModel`.
- Not every caller wants the same answer. Kotlin's `siteToHost` gives the
  whole host and Swift's `lookupHost` the site; keep both functions.
- Extension: every one of its 25 domains is kept apart by the new core
  rule (checked against `harden-quick`'s table and `psl` 2.1.265). The
  list can go once no supported app version lacks that rule.

**Tests to port.** `tests/hosts.rs` and `fixtures/hosts.json` (116 hosts),
`flows/tests/site_hosts.json` (50), `ListTest` and `LongListTest` site
cases, the site cases in `CoreUnitTest.kt`, and the 130,096 addresses
above. The 25 extension domains become a test.

**Deleted once proven.** About 150 Swift and 125 Kotlin lines, and
`login_page.rs`'s number reader. Wrappers of about 40 lines a side stay.

### 4.2 `password_import.rs`

The apps agree on 500,000 of 500,000 generated files and on 710 vectors,
so the proof is exact equality.

**Core.**

```rust
pub enum ImportError { NotText, NoColumns, Empty, TooLarge }   // 32 MiB limit
pub struct Row { title, url, username, password, notes, otp }  // wiped on drop, no Debug
pub struct Plan { entries, duplicates, repeated, unusable, no_passwords }
pub fn read(data: &[u8]) -> Result<Vec<Row>, ImportError>;     // parseCSV, columns, Keeper's shape
pub fn plan_rows(rows: Vec<Row>, existing: &[Entry], now: u64, rng: &mut impl CryptoRng) -> Plan;
pub fn not_in(existing: &[Entry], entries: Vec<Entry>) -> Vec<Entry>;
```

It reuses `sites::{trim, lower, clean, without_www, root_key}`,
`totp::parse_otpauth`, `Totp::from_secret` and
`login_page::normalize_login_url`. The CSV reader is new; `csv.rs` only
writes.

**Interface.**

```rust
#[uniffi::export] pub fn plan_password_import(data: Vec<u8>, existing: Vec<Entry>, now: u64) -> Result<ImportPlan, ImportError>;
#[uniffi::export] pub fn plan_import_rows(rows: Vec<ImportRow>, existing: Vec<Entry>, now: u64) -> ImportPlan;
#[uniffi::export] pub fn import_not_in(existing: Vec<Entry>, entries: Vec<Entry>) -> Vec<Entry>;
#[uniffi::export] pub fn new_login(site: String, username: String, password: String, notes: String, quick: bool, totp: Option<Totp>, now: u64) -> Entry;
```

- `plan_import_rows` is for Apple's credential exchange; its count of
  unsupported items stays in Swift.
- `new_login` replaces Swift `EntryList.new` and Kotlin
  `PasswordImport.newEntry`, which other screens also call.
- Errors cross as codes; the apps keep the translated words.
- Passing whole `Entry` values copies the vault's passwords across once
  an import. That is acceptable for a rare action; `not_in` on 5,000
  entries was slower across a boundary in the Blood trial (4.2 ms against
  1.5 on the JVM) and is called once.

**Call sites.** Swift: `AppModel.swift` 2606 and 2648,
`CredentialExchange.swift` 59-61. Kotlin: `Controller.kt` 4364 and 4387
(limit at 4356 and 4453), `DesktopModel.kt` 3772 and 3792 (limit at 3771
and 3833), `CodeImport.kt` 96.

**Tests to port.** `ImportTest.swift` (222 lines), `PasswordImportTest` in
`CoreUnitTest.kt`, `BackupTest`'s export-then-import check,
`vectors/password_import.tsv`, and the harness with Rust as a runner.

**Deleted once proven.** `PasswordImport.swift` (279) and
`PasswordImport.kt` (306), less wrappers and words of about 60 a side.

### 4.3 `list_model.rs`

The specification is `blood/list_model/DIFFERENCES.md`, and
`harness-list_model/src/rule.rs` (524 lines) is already a Rust version of
the rule to start from. The apps disagree on 1,462 of 11,675 cases, nearly
all file and folder order, so decisions 1, 2, 4 and 5 come first.

**Shape: keep the list in Rust; do not send the vault on each keystroke.**
On a 5,000-entry vault, sending the entries each time already lost to the
old code in places: search 6.8 ms against 3.1 on the JVM, a site page
2.7 against 0.9 on the Mac and 4.4 against 0.9 on the JVM. The old Swift
was slower elsewhere (Name order 27.7 ms against 7.2). These are the Blood
trial's numbers; nothing was timed with UniFFI records or on a phone.

```rust
#[derive(uniffi::Object)] pub struct ListIndex;      // built once for each change of the vault
ListIndex::new(rows: Vec<ListRow>) -> Arc<Self>      // id, host, username, title, label, kind, dates, folder: no secrets
fn view(&self, query: String, sort: SortBy, filter: ListFilter) -> ListView  // row numbers and section starts
fn site(&self, host: String) -> Vec<u32>
fn files(&self, folder: String) -> FolderView
```

Before writing it, time `view` with 5,000 rows on the slowest supported
phone. Dates, "2 days ago", file sizes and translated headings stay in the
apps.

## 5. Inventory and verdicts

"Secrets" means the code handles passwords, codes, keys or card numbers.

### Move now or after a decision

| Logic | Swift | Kotlin | Secrets | Known differences | Tests | Verdict and Rust module |
|---|---|---|---|---|---|---|
| Site rules | 172 / 101 | about 125 | No, but decides where they go | Yes, 4.1 | ListTest, LongListTest; CoreUnitTest | Now: `sites.rs` |
| Password import | 279 / 199 | 306 / 208 | Yes | None in 500,000 | ImportTest; PasswordImportTest | Now: `password_import.rs` |
| List, search, groups, folders | 692 / 448 | 633 / 346 | No | 1,462 of 11,675 | ListTest (114 checks), LongListTest (34); engine `list` (89) | After decisions: `list_model.rs` |
| Agent MCP | 375 / 337 | 325 / 280 | Guards them | Setup text; grant kept over a relaunch on the Mac only (by design) | AgentTest; AgentRotationTest | After S1: `agent_tools.rs` |
| Agent rotation | 1,040 / 781 | 776 / 551 | Yes | 6.2 | Same | After S1: `agent_tools.rs` |
| Random-character passwords | 69 / 47 | 49 / 33, and a third in `RemoteAgent.kt` with other symbols | Yes | Alphabet in the third | AgentTest; FittedPasswordTest | Now: `genpass.rs` |
| Browser requests, setup codes | 251 / 213 | 208 / 166 | Yes | Kotlin drops the page's address on save | BrowserRelayTest; BrowserBridgeTest (19 tests) | After f: `browser_requests.rs` |
| Card scan | 137 / 106 | 130 / 96 | Card numbers | Swift takes non-Latin digits, Kotlin does not (read, not run) | CardScanTest on both | Now: beside `idscan.rs` |
| Limits on repeated Gets | 114 / 70 | 91 / 56 | No | Same rule, stored differently; keep each stored form | Yes | Now: a pure function |
| Join progress | 141 / 90 | 120 / 67 | No | Name cut at 64 characters or 64 code units | JoinStepsTest on both | Now; words stay |
| Trust changes (re-pin, identity check) | about 145 | 117 / 65 | No, but security | None known | RefreshTest, IdentityTest; RepinTest, IdentityCheckTest | Now; words stay |
| Item titles, last four, can it be saved | 108 / 72 | 71 / 37 | Card numbers | Digits; Kotlin translates kind names | ItemsTest; ItemDatesTest | Now: `item.rs`; dates stay |
| Placing imported codes | about 60 in `AppModel` | 120 / 87 | Yes | None known | CodeImportTests | Now: `code_import.rs` |

### Wave 3: later, and only with a plan of its own

| Logic | Swift | Kotlin | Why later |
|---|---|---|---|
| Automatic sync, links, locked changes | 5,666 | AutoSync 3,848, Link 567, Store 3,026 | Protocol, threads and storage are interleaved; retry timing differs by platform on purpose |
| Asking for logins, codes, SSH signatures | 1,631 | AskFirst 130, LoginAskWords 145, parts of AutoSync | Tied to sync's sessions |
| Setup, add device, unlock, emergency key, share | 3,141 | Engine 3,232, Emergency 466, PictureLink 389, desktop hosts 1,199 | State machines need separating from their sockets |
| Message framing and JSON | 257 | 706 | Goes with the above |
| Quick tier policy, vault sessions, storage | 3,735 | Quick 1,256, VaultSession 1,405 | Stored formats must not change by a byte |
| Co-signer and watch | about 1,611 | 965 | Clean edges, but protocol code |
| Sharing | 504 | 59, and part of VaultSession | Merge rules are already in Rust |

### Leave native

| Logic | Reason |
|---|---|
| Auto-lock timer (22 / 23 lines) | Too small. Share only the constants, if anything |
| Clearing the clipboard after 60 s | Platform calls |
| Daily reminder (121 / 145 and 76) | Local time and notifications |
| Breach check's web requests | Networking. The analysis is already in Rust |
| Error words | Translated by each app. The core returns codes |
| Dates, "last used", file sizes | Locale |
| Note editor | Bound to each text field |
| Passkey web messages, app links, Android autofill policy | Android only; they should call `sites.rs` |
| Settings and folder migrations | Different stores on each platform |

Already in Rust, needing nothing: password history, labels, one-time
codes, word passwords, ID scan, Wi-Fi codes, CSV export, reading code
exports, health analysis, activity and use history.

## 6. The agent, SSH and browser programs

### 6.1 MCP: one server, two copies

`AgentMCP.swift` and `AgentMcpLocal.kt` offer the same 20 tools. I
compared the texts by script: all 20 descriptions are the same. They answer
the same four methods with the same error codes. This is a clean move:
the tool table, argument checks, the paging and the JSON answers.

`agent/AgentMcp.kt` (555 / 495) is a different server with 13 tools of
its own (`vulti_get`, `vulti_add`, `vulti_need_logins`) for bots on their own
machine. It is not a third copy. Only the JSON-RPC handling and
the note, label and paging rules overlap.

### 6.2 Rotation

The same state machine twice: started, armed, filled, committed, aborted.
Differences found by reading:

- `vulti_set_site`: Kotlin requires a valid host; Swift only something with
  a dot and no space, so it can store a site the core later refuses.
- The vault a grant belongs to: Swift compares the vault's public key,
  Kotlin the slot's name. The key is the safer test.
- Ties in the list are ordered by Swift's or Kotlin's string order.

**Interface.** The app keeps the vault session, the sheet and the clock.
Rust keeps the grant and rotations, and returns what to do:

```rust
#[derive(uniffi::Object)] pub struct AgentTools;   // grant, rotations; wiped on drop
fn message(&self, frame: Vec<u8>, vault: AgentVault, now: u64) -> AgentStep
fn done(&self, step: u64, result: StepResult, now: u64) -> AgentStep
fn fill(&self, host: String, from_browser: bool, now: u64) -> Option<AgentFill>
fn filled(&self, rotation: String, report: AgentFillReport)
enum AgentStep { Reply(Vec<u8>), AskUser(AgentAsk), Propose(Entry), Save(Entry), Settle { record, keep }, .. }
```

`AgentVault` should be the logins the grant allows, not the vault.

### 6.3 SSH agent: already done

`crates/vulti-core/src/ssh.rs` (613 / 485) reads the agent protocol, the
key formats and what may be signed. `SshAgent.swift` (388 / 294) parses none
of it: it calls `sshAgentRequest`, `sshDescribe` and `sshAgentSignature`.
What is left in Swift is the Secure Enclave, the socket, the caller's name
and the words. Kotlin has no SSH agent.

`SshAsks.swift` (286 / 203) belongs with the other asks in wave 3. If
Windows and Linux are to get an SSH agent, the protocol is ready.

### 6.4 Browser bridge

Two copies of the request handling, over sockets and caller checks that
must stay native. The extension's side does not duplicate it. One
difference: on save, the Mac passes the page's address so the login keeps
its login page; the desktop copy drops it.

`crates/vulti-host` is not the shipped browser host. Its first lines say
it is for development only, with a key in a plain file. The shipped ones are
`vulti-relay` (Rust, Windows and Linux) and `apple/NativeHost` (Swift).

### 6.5 The helper programs

| Program | Today | Verdict |
|---|---|---|
| Browser host and MCP relay, Windows and Linux | `vulti-relay`, Rust, 474 lines, 8 tests | Keep |
| Browser host, Mac | `apple/NativeHost/main.swift`, 137 | Replace with `vulti-relay` |
| `vulti-mcp`, Mac | `apple/MCP/main.swift`, 199 | Replace with `vulti-relay` |
| `vulti-agent` | JVM: 1,434 lines in `desktop/agent` over the whole Kotlin engine | Rust, as wave 3's pilot |

**Mac helpers.** They hold no keys. Two things need care: the app accepts
only a helper at its own path, with its own identifier and the app's team,
so keep both file names and identifiers; and `vulti-mcp` restarts itself
when an update replaces it, which `vulti-relay` does not do yet (no such
code found; the 120 Rust lines in the table are for this).

**`vulti-agent`.**

- *What it would delete*: 1,434 lines of Kotlin (`AgentMain`, `AgentMcp`,
  `RemoteAgent`, `AgentSaves`, `SealedGrants`), the bundled Java runtime,
  the launchers, and `agentImage`, `agentDist` and `agentTar`.
- *What it needs first*: `RemoteAgent.kt` calls the Kotlin engine for
  joining a share, automatic sync, storage and the quick tier. None of
  that is in Rust. A member's part of it would be a third implementation
  until the apps use it too. That is the real cost, and why it is the
  pilot: one role, no screen, no battery, and an existing owner to test
  against.
- *One static file?* Not at first. tailcat is a Go library, built only
  as a shared library today. iroh (`crates/vulti-net`, Rust) is on trial
  and keeps its own lock file. Finding devices on the local network uses
  a Java library; I found no Rust one in `Cargo.lock`. A first version is
  one program with `libtailcat` beside it and no Java.
- *Platforms*: the same five as now (Linux x64 and arm64, macOS arm64 and
  x64, Windows x64). `vulti-relay` already builds for them. A fully
  static Linux build has not been tried.
- *Must keep*: the `~/.vulti-agent` folder readable as it is (keys, store,
  `saves.json`, `grants.json`), the command line, the tool names and the
  download names, or every bot has to join again.
- *Tests*: `RemoteAgentTest.kt` (9 tests, 648 lines) needs a version that
  runs the program against the Kotlin owner; `check-runtime.py` and
  `flows/agent_mcp.py` already drive it from outside.
- *A gain*: Java cannot wipe a password from memory; Rust can.

### 6.6 Rules that must have exactly one implementation

| Rule | Where it is now |
|---|---|
| A local agent's tool answers carry no password field. They do carry notes, which may hold secrets (documented) | Both rotation files |
| Tools work only on logins the user picked, until the time given, in the same vault, unlocked | Both |
| A fill goes only to an armed login's site, within two minutes. **Gap: S1** | Both |
| A fill is answered only when a browser started the helper. On Windows this cannot be checked (documented) | Both bridges, before the rotation |
| A new password is kept only after a change form had it, and never dropped once one did | Both |
| Moving a secret never returns it | Both |
| A bot gets an ask-first password only inside a grant | Sealing is in Rust (`ask_first.rs`); the checks in `RemoteAgent.kt` |
| A bot never holds a one-time code's secret | Rust (sharing) |
| An SSH signature is made only for bytes the core recognises, after the user saw what they are | Rust; the prompt in Swift |

"Tools never return a password" holds for the local agent only. The
remote one returns them by design (`docs/REMOTE-AGENT.md`), so the two
servers must not share one tool table.

## 7. Wave 3

Do not port it file by file. Write each session as a Rust state machine
that takes received bytes and the time, and returns bytes to send and
things to ask; the apps keep sockets, keys and screens. Order: rename a
vault (about 100 lines a side), then the Rust `vulti-agent` as a member,
then setup and unlock, then automatic sync. Each needs old and new devices
tested against each other, and a cryptographer for anything that touches a
protocol message.

## 8. Proof before any app code is deleted

1. The harness for the module with Rust as the fourth runner beside
   Swift, Kotlin and Blood. Any case where the two apps agree and Rust
   does not is a failure.
2. The stored vectors as Rust tests.
3. The apps' own tests, unchanged, with the new path on.
4. A switch in the apps, as `VultiHarness --blood` and
   `-Pvulti.blood=on` did, that runs old and new on the same input. In
   test builds a difference fails; in a release it uses the old answer and
   records only the kind of difference, never the text.
5. One release with the new path on and the old code present. Then delete.

## 9. Risks

- **Copying.** UniFFI copies every record. Nothing here has been timed on
  a phone or watch. Step d must be before it is designed further.
- **Size.** Not measured. For scale: `libvulti_ffi.so` in the tree is
  8.6 MB on 64-bit Android; seven Blood modules added 1.98 MB to the Mac
  app, but these are Rust modules in a library already linked. Measure
  each step with `vulti-blood/scripts/sizes.sh`; the watch must not grow noticeably.
- **32-bit.** The build scripts already make `armeabi-v7a` and watchOS
  `arm64_32`. The watch app ships the first. The second needs `rust-src`;
  without it the script warns and leaves those watches out. New code must
  not assume 64-bit sizes.
- **Startup.** Not measured. The library is already loaded at start.
- **Secrets in transit.** To my knowledge UniFFI does not wipe the
  buffers it copies through; I did not check its source. Import and
  rotation would cross more often. Pass only the fields needed, wipe on
  the Rust side, and give such records no readable `Debug` or `toString`.
- **Errors.** A Rust panic becomes an app exception. New functions should
  return codes and take any input, and the damaged-input tests should
  cover them.
- **Shared-hosting rule.** Old and new versions disagree on a login's
  site for 12 domains until all of a user's devices are updated. That is
  step a's risk, not Rust's, but step b inherits it.
- **Review.** Steps b, f and h decide where passwords go.

## 10. What to keep from Blood

- Runnable now: `harness-list_model` and `harness-password_import`. They
  build the old apps from commit `0b6c407`, so they keep working after the
  app code is deleted. They need `kotlinc`, `swiftc` and the JNA jar.
- What breaks: they name `vulti-core` at `336499a` and cut functions out of
  the sources by name. Moving either to a newer commit fails if a function
  was renamed. Leave the app pin where it is, and add Rust by path.
- The vectors are plain files and need no Blood.
- When Blood publishes a release: build the import and
  one-time-code modules with `scripts/build-blood.sh`, run their two
  harnesses, and note pass or fail. Stop
  there unless both pass.

## 11. Corrections to the first-step plan

1. It gives 161 exports; the survey counted 167 free functions (and 100
   methods).
2. The extension no longer has a matcher to prove against. It asks the app;
   only a first-pass list remains.
3. The Kotlin site rules are not all in `PasswordImport.kt`. They are in
   three files, and Rust has a second reader in `login_page.rs`.
4. The Swift and Kotlin address readers differ, which it did not say. Now
   measured (4.1).
5. "4" Kotlin call sites for the list model is far too low. The model is
   plain functions, not a type, so the search missed them: 14 other
   files use it.
6. "Try plain records first" for the list is not the right start: the
   Blood trials already showed that passing the vault on each call loses.
7. No crate in `Cargo.lock` gives ordering or Unicode normalisation; it
   assumed crates would shorten this.
8. "A small net saving" is about zero for this step alone, and generated
   code grows.
9. File order was left out of the step but is most of the disagreement
   inside the list model. It is decision 1.

## 12. What was run and what was read

Run: line counts; call-site searches; a script comparing the 20 tool
descriptions; the Swift and Kotlin address readers on 130,096 addresses,
with a copy of `harden-quick`'s uncommitted `normalize_host`; the 25
extension domains against the same.

Not run: any Vulti test, build or harness; any phone or watch. Agreement
and timing figures for the list, import and Blood trials are from those
reports. Everything about the agent, the bridge and `vulti-agent` was
read, S1 included.

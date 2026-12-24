# Browser extension: which site gets a login or a card

Branch `harden-extension-site`, from 336499a. Worktree `/Users/dev/Dev/Vulti/worktrees/harden-extension-site`. Not pushed.

**The suspected bug is real, and the released 26.6 extension has it.** In a real browser, a frame on `evil.gob.mx` inside a page of `tramites.gob.mx` received the username and password saved for `tramites.gob.mx`, and Vulti submitted the form to it. Five issues were confirmed and fixed. Each has a test that failed before the fix and passes after it.

"Before" was run on both the starting commit and the extension in tag `v26.6`, in headless Brave, with `flows/drivers/frames.mjs`. Every test page reports what is typed into its boxes, so a leak is what the attacker's page actually received. Issue 5 was run in the worker harness only.

## How a login is matched

- **The app decides which logins belong to the tab's host.** `query`, `agent-fill` and the rest go through `normalize_host` (Public Suffix List). That part was right: a page never gets another site's login by asking.
- **The extension alone decided which frames of the page count as the same site.** The app is told only the tab's host. It releases the login or cards, and never learns which frame they go into. There was no second check.

`siteOf` was used in ten places in `extension/background.js`:

| Use | What it decided | Releases a secret |
|---|---|---|
| `fillFrames` | Get: which frames on other hosts get the login | yes |
| `cardHosts` (two uses) | Fill card: which frames get the card; which frames are a payment provider's | yes |
| `agent-check` message, `agentCheck` (two uses) | which frames may ask for an agent's fill, and get it | yes, though the app also checks the frame's own host |
| the report's `other_site_frame` | words only | no |
| `getPending`, the kept username, the popup's last login, `tabs.onUpdated` | whether a typed login is still offered, and whose card the popup opens on | no; seen by the user only |

Change-password fills by a person go to the top frame on the exact host. An agent's change fill also tries frames on that same host.

## 1. A frame of another owner's got the page's login or card

Commit `b6fb85e33a241a0932be8bad72508d50d7c18966`

**Wrong.** `siteOf` took the last two names of a host, or three for a short list such as `co.uk`. Of 1,225 pairs in the test table, 18 were wrongly one site.

- Wrong: `gob.mx`, `lg.jp`, `nhs.uk`, `公司.cn` (`xn--55qx5d.cn`), `github.io`, `pages.dev`, `vercel.app`, `blogspot.com`, `s3.amazonaws.com`, `herokuapp.com`, `web.app`, and **any two hosts written with a trailing dot** (`bank.com.` and `evil.com.`).
- Right: `co.uk`, `com.au`, `co.jp`, `com.br`, IPv4 and IPv6, `localhost`, single names, punycode. Upper case, Unicode and ports never reach it: the browser's URL parser normalises them first.
- For logins, a hard-coded list kept `github.io` and similar hosts apart. **Fill card did not use that list.**

**What an attacker needs.** A page on a host sharing the mishandled suffix, shown as a frame inside the victim's page (an embed, a widget, an advert), and a user who presses Get or Fill card there.

- Login: the victim's page must have no sign-in box of its own on show, and the frame must be visible.
- Card: neither is needed. Any such frame gets it, at any depth.

**What they get.** The username, password and current 2FA code, sent to them automatically; or the whole card with CVV. They cannot get it just by luring the user to their own page. **Severity: high impact, narrow conditions.** The `github.io`-type hosts matter most, for cards.

An agent's armed fill also went into a site framed by another owner's page. The password landed in its own site's form, so this is not a disclosure by itself.

**Proof** (before, same on 26.6):

```
gob_login          FAIL  it received user=ana@example.org, pw=Victim-Pass-1, sent=username=...&password=Victim-Pass-1
trailing_dot_login FAIL  it received user=ana@example.org, pw=Victim-Pass-1, sent=...
gob_card           FAIL  it received number=4111111111111111, expiry=12/31, holder=ANA TEST, cvv=987
github_card        FAIL  it received number=4111111111111111, ...
agent_frame        FAIL  it received user=ana@example.org, pw=Victim-Pass-1
```

After: all `ok`. In `extension.mjs`: `frame_sites` (all 2,450 ordered pairs), `frame_cards`, `frame_sites_old_app`, `agent_frame_sites`, `save_across_hosts`. The table is `flows/tests/site_hosts.json`; a Rust test checks it against `normalize_host`, so the two cannot drift apart.

**Fix.** `siteOf` is gone. The extension asks the app with a new request, `agent-sites`, answered with `normalize_host` by the Mac app, the desktop app and the dev host. Without a clear answer, only the very same host counts. No suffix list is in the extension. The shared-hosting list stays as an extra refusal, and now covers cards.

**Compatibility.**

| Extension | App | Result |
|---|---|---|
| new | new | safe; frames on the site's other hosts are filled as before |
| new | old | safe; frames on **other hosts** of the same site get nothing until the app is updated, and a login typed on one host is not offered on another (it is kept, and offered back on its own host) |
| old | new | **still exposed.** The old extension never asks, and the app cannot tell. Only updating the extension fixes it |
| old | old | exposed |

The request is named `agent-` because released helpers do not start the app for such messages.

## 2. Sandboxed content on the site's own host got its login or card

Commit `fa5a0a063bf51eea63c42137f822111a6f23815d`

**Wrong.** The fill checked the address only. A frame or page in a sandbox (a user's upload, a preview) has the site's address but not its origin.

**Needs:** a site that shows untrusted content that way on the same host, and a user who presses Get or Fill card, or an armed agent fill. **Gets:** the site's login, the card, or an agent's old and new password. **Severity: high impact, few sites.** 26.6 is affected.

**Proof:** `sandboxed_login`, `sandboxed_page`, `sandboxed_card`, `sandboxed_change`: all FAIL before with the values received, `ok` after. **Fix:** the three fill scripts stop when the origin is opaque. No change to what is said to the app, so it holds with any app.

## 3. A payment provider's frame inside another company's frame got the card

Commit `bf85d1f0fcac1c1b20476612a93b3eb70e891538`

**Wrong.** Once a shop showed, say, Stripe's card frame, every Stripe frame in the tab was filled, including one inside an advert's frame.

**Needs:** a third-party frame on a checkout page that uses the same provider. **Gets:** the card typed into the provider's form for the attacker's own account. The attacker does not see the number, but could charge or store the card there (inferred from how such providers work, not tested against one). **Severity: medium.** 26.6 is affected.

**Proof:** `nested_provider`: FAIL before, `ok` after, including a provider's frame inside the shop's own payments frame. **Fix:** every frame above the provider's must be the site's or its provider's. A browser that does not name the frames above gets provider frames filled only directly in the page. Holds with any app.

## 4. Fill card filled boxes the user could not see

Commit `ee336aa1e095abff5687d20c99b2c545aed4bab5`

**Wrong.** Boxes that were faded out, off the page or a pixel wide were filled.

**Needs:** the user presses Fill card on the attacker's own shop. **Gets:** the CVV, expiry and name when the user saw only a number box. **Severity: low.** The popup does say which parts it filled. 26.6 is affected.

**Proof:** `hidden_card_boxes`, four ways of hiding: FAIL before, `ok` after. **Fix:** a box must be on show and at least 8 pixels each way. Drop-down lists are exempt, since shops often draw their own over them. All 14 checkout sites still pass.

## 5. A page that moved while the popup was open got what was meant for the first site

Commit `9c9e797bf659bb51f73b08d9d7e6b174c16d189e`

**Wrong.** Fill card, "Fill on <site>", Generate, Add and Edit used whatever site the tab held when the button was pressed, not the one shown.

**Needs:** a page that sends the tab to the attacker's between the popup opening and the press. **Gets:** a card approved for another shop, a login the user picked for the first site, or a new or current password. **Severity: medium, needs timing.** 26.6 is affected.

**Proof:** `tab_moved_under_popup`: 6 FAIL before (also on 26.6), 6 `ok` after. This ran in the worker harness only; I did not check in a real browser that the popup stays open through such a move. **Fix:** the popup names the site it shows, and the worker compares. The popup and worker ship together (their shared number went from 12 to 13). Holds with any app.

## Checked, and no fix needed

- **http and https:** a login is never filled on http, except `localhost` and `127.0.0.1`.
- **A form that posts to http:** the login is filled but was not sent in Chromium (`plain_http_action`). Not checked in Firefox or Safari.
- **`srcdoc` and `about:blank` frames:** nothing filled (`blank_frames`). A frame the page writes with `document.write` takes the page's address and is filled; it is the page's own content.
- **Messages (read, not tested further):** the extension listens to no `postMessage`, and has no external messages or web-accessible files. Requests for logins are taken only from its popup. The host sent to the app comes from the browser.
- **Logs (read):** the extension logs nothing; the native side logs no host, login or password.

## Tests run

| What | Result |
|---|---|
| `cargo test -p vulti-host` | `test result: ok. 1 passed; 0 failed` (new test; there were none) |
| `cargo test -p vulti-relay` | `test result: ok. 8 passed; 0 failed` |
| `cargo test -p vulti-core --test quick` | `test result: ok. 12 passed; 0 failed` |
| `node flows/drivers/extension.mjs` (27 cases) | `all checks passed` |
| `node flows/drivers/frames.mjs`, and with `--old-app` | `all checks passed` both times; on the 26.6 extension `14 check(s) failed` |
| Desktop `BrowserBridgeTest`, `AgentRotationTest`, `WindowsCallerTest` | 20, 6 and 8 tests, 0 failures |
| Mac `VultiHarness --relay` with the real helper | `all checks passed` |
| `node flows/drivers/sites.mjs` (172 sites) | **`167 passed, 5 failed`**: s091, s116, s122, s123, s170 |
| `flows/tests` unit tests | `Ran 18 tests`, `OK` |
| `vflows.py check`; `i18n.py check`; `build-extension.sh` | `model ok`; `10 languages complete`; both packages built |

**The five failed sites are not explained by these changes, but I could not get a clean run.** The computer was at a load of 90 to 160 throughout. I ran the five again three times with the new extension and three with the original, in turn: all five failed at least once with the original too, and each run failed a different set. s170 failed most: it passed 1 of 5 further runs with each version. The full run should be repeated on a quiet computer before release.

## What remains

- **Users on the 26.6 extension stay exposed until it is updated**, whatever app they have. The Mac app carries an unpacked copy; the stores' copies update on their own.
- Not run: Firefox and Safari (no Firefox here; Safari needs a signed build), real Windows and Linux, Android. Swift was tested through the real helper, built unsigned here, not in the app itself.
- A sandboxed page's popup says "The page changed; nothing was filled", which is safe but not the true reason.
- A page can raise the "+" save offer with values it chose, since a form it submits by script counts as a real submit. It can only offer a login for its own host, and the user must press Save. Read in the code, not tested; the comment in `content.js` says otherwise.
- Login boxes a pixel wide or off the page are still filled, on the login's own site only.
- By design: a login goes to every subdomain of its site, and ports are ignored.
- Commits carry `Co-Authored-By: Claude Opus 5.6`, the model that did the work, not the Fable 5.2 line in the task.

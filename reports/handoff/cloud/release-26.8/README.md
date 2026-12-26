# Release 26.8: two patches, applied to no branch

For `git am`, in this order, on `release-26.8` (`1eb3931`). Decision 34: prepared only; whether they go out is the owner's.
They are the two findings where a password can leave for another site (`agent-review-3.md`, part three, items 1 and 2).

| Patch | Kotlin | Swift |
|---|---|---|
| `0001`: `used` with `on` adds a site to a login only from a relay a browser started | run | read only |
| `0002`: `vulti_set_site` refuses another site, and sends the user to Edit | run | read only |

Desktop, `AgentRotationTest` and `BrowserBridgeTest`, on Linux: 28 passed with both. With the old code and the new tests, 3 failed: `aProgramAddsNoSiteToALogin`, `aToolMovesNoLoginToAnotherSite`, `usedOnAnotherSite`.
**Not run:** the full suites, any Swift, a real browser. No crypto, format or dependency changed.

- A site that a program added before stays with its login, and an agent's fill still goes there. The user sees it in Edit.
- `0002` takes something away: an agent can no longer follow a site that moved. The user moves the login.

On a Mac, with both applied: the typechecks, then the harness `--agent` and `--couple` (`CoupleTest.swift` now speaks as a browser's relay for `used`).

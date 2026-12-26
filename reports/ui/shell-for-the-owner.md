# Three things in the Swift, for the owner

2026-12-26, read at vultisig/vulti `3f6bfc16` while porting. **Nothing was changed in the Swift.** The Blood port
does the same in the first two, and tells the third.

| | Where | What it does | To decide |
|---|---|---|---|
| **The app's own team** | `apple/Shared/Core/BrowserBridge.swift:574-583` (`ownTeamId`), used at `:502-504` and `:526-529` | The check on who may use a helper socket asks for the app's signing team. If the app cannot read its own team, it goes on without that part, as an unsigned build does, and logs nothing | Should a signed app refuse, or at least log it? My suggestion: refuse when the app is signed and the team cannot be read |
| **Browsers that do not count** | `apple/Mac/BrowserService.swift:97-105` (seven browsers) and `apple/Shared/Core/BrowserBridge.swift:543-545` (three teams) | Helpers are set up for Chrome, Brave, Edge, Chromium, Vivaldi, Arc and Firefox. Only Google, Brave and Mozilla count as "a browser started it", so in Edge, Vivaldi, Arc and Chromium an agent's fill is not answered. Get and Save are not affected | Is that meant? If not: add the teams of Microsoft, Vivaldi and Arc's maker, read from their signed apps. Chromium builds have no one team |
| **A refused delete is not told** | `apple/Shared/Core/Identity.swift:148-150` and `:562` (the status is dropped). Used for SSH keys (`SshAgent.swift:188-190`, from `AppModel.swift:2995-2999`), a co-signer's share (`Cosigner.swift:183-187`), an agent's kept access (`AgentRotation.swift:320`), the quick key's old copy (`MacShared.swift:82, 87`) | If the keychain refuses to delete an item, the app goes on as if it were gone. **Seen on the Mac** between two test programs without a provisioning profile: status -25244, the item stays (`reports/handoff/mac/ui/shell-mac.md`). With a profile the same delete worked. So a released app should not meet it for its own items, except for old ones left in the login keychain by a build without a profile. A refused **replacement** is told: the write then fails | Should the Swift tell the person too? The Blood stores now return the status, and each caller has to answer it |

# What the SSH agent's socket lets in

The Swift's rule (`apple/Shared/Core/SshAgent.swift:302-309`), ported as it is to `blood/ui_shell/account_door.blood`. It is weaker than the helpers' check
on purpose: `ssh`, `git` and `scp` are not ours, so there is no signature to ask for. The same holds for the system's own `ssh-agent`.

- **In:** every program that runs as this account, also a malicious one, and one that another program or a page's exploit started. Nobody else's account.
- **What it can do there:** ask which keys there are (their public keys and names), and ask for a signature.
- **What stops a signature:** the person's touch or password, once for each (`SshAgentService.swift`, `sign`). The question names the use ("sign in as git"), the key and the program ("ssh (git)"), **not the server.** The program chose its name itself, so it proves nothing.
- **Root** can put itself in this account's place, here as anywhere on the Mac.
- `uid == getuid()` compares the other side's effective account with this app's real one, as in the Swift. For an app they are the same.

Nothing to decide, unless the list of public keys should also wait for the person: today any program of the account can read it unasked, also while Vulti is locked.

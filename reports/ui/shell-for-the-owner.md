# Two things in the Swift, for the owner

2026-12-26, read at vultisig/vulti `3f6bfc16` while porting. **Nothing was changed.** The Blood port does the same in both, so that the two agree.
Neither was tried on a Mac.

| | Where | What it does | To decide |
|---|---|---|---|
| **The app's own team** | `apple/Shared/Core/BrowserBridge.swift:574-583` (`ownTeamId`), used at `:502-504` and `:526-529` | The check on who may use a helper socket asks for the app's signing team. If the app cannot read its own team, it goes on without that part, as an unsigned build does, and logs nothing | Should a signed app refuse, or at least log it? My suggestion: refuse when the app is signed and the team cannot be read |
| **Browsers that do not count** | `apple/Mac/BrowserService.swift:97-105` (seven browsers) and `apple/Shared/Core/BrowserBridge.swift:543-545` (three teams) | Helpers are set up for Chrome, Brave, Edge, Chromium, Vivaldi, Arc and Firefox. Only Google, Brave and Mozilla count as "a browser started it", so in Edge, Vivaldi, Arc and Chromium an agent's fill is not answered. Get and Save are not affected | Is that meant? If not: add the teams of Microsoft, Vivaldi and Arc's maker, read from their signed apps. Chromium builds have no one team |

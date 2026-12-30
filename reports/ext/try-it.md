# Try the browser extension

30 December 2026. **Test vaults only**: an experiment, no cryptographer has reviewed it. Nobody has done these steps with an installed app yet; scripts have done what they
lead to, on Linux (`report.md`).

**No download is needed: the app brings the extension.** At its start it lays two folders beside its own files and tells the browsers which program answers. That needs
a build that has the extension in it (Mac: `mac/ui-shell/bundle.sh --extension`, or the Safari plugin; Windows: a test installer; Linux: branch `vulti-wip/ext-two-vaults`) and,
at each start, the mend on `vulti-wip/ext-hosts-at-start`.

| | The folders are in |
|---|---|
| Mac | `~/Library/Application Support/<the app's name>/` |
| Windows | the app's own folder under `%LOCALAPPDATA%` |
| Linux | `~/.local/share/vulti-blood/` |

`<the app's name>` is `NAME` in `blood/ui_app/core/own_name.blood`: "Vulti Blood Screens" on main.

**Chrome, Brave, Edge**
1. Start the app once, with a test vault. Then restart the browser.
2. Open `chrome://extensions` (`brave://extensions`, `edge://extensions`) and turn on Developer mode.
3. Load unpacked, and choose the folder "Vulti Extension". On a Mac, Command-Shift-G takes a pasted path.
4. The puzzle piece in the toolbar, then the pin beside the app's name.
5. On a login page press its button: the app asks for you, then it fills.

**Firefox**
1. Start the app once. Then open `about:debugging#/runtime/this-firefox`.
2. Load Temporary Add-on, and choose `manifest.json` in "Vulti Extension (Firefox)".
3. Firefox forgets a temporary add-on when it quits. One that stays has to be signed by Mozilla.
On Linux it works where Firefox has a `~/.mozilla` folder, and not in a Snap or Flatpak Firefox: as the released app.

**Safari**: inside the Mac app, through the Mac's queue (`mac.md`). It has not been used in Safari by anyone.

**With the released extension beside it** each fills for its own app: the names and ids are different. Both have the same shortcut, Command- or Control-Shift-L; press the button instead.

**"The Vulti app isn't reachable":** quit the app and the browser, start the app, then the browser. If it still says so, look for `<host name>.json` in the browser's
`NativeMessagingHosts` folder (`HOST` in `own_name.blood`): when it is missing, the build has no extension in it.

Worth trying: a page with two logins; a site with a code; the app locked; a new login typed by hand (is it offered to be saved?); a card at a checkout; two vaults.
Say which browser and version, which build, and what was on the page.

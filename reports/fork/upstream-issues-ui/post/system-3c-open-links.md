Title: [ui] macOS: tell the app about a link it was opened with
Labels: enhancement

**Problem**
Nothing tells an app about a link of its own scheme that was opened, because the app delegate does not implement `application:openURLs:`. Read on 0.0.25 (427981f4) and dev (fa9bf527).

**Proposed behavior**
A message for each opened link, also for the one that started the app.

**Alternatives**
Replacing the delegate's method from a shim.

One way to do it is on the branch https://github.com/vultisig/blood/tree/vulti/ui-system, for reference only.

Related: #4260 (files opened from the Finder).

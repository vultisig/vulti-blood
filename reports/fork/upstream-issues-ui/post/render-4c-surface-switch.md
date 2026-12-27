Title: [ui] One switch for frosted and glass surfaces
Labels: enhancement

**Problem**
`frost` and `glass` are set by hand on every `Style`. An app that wants to turn them off together, for example when the system asks for reduced transparency or increased contrast, has to go through all of its styles. Read on 0.0.25 (427981f4) and dev (fa9bf527).

**Proposed behavior**
One value that turns named surfaces (sheet, bar, popover) into styles for the current settings, so that a change of the setting is a change in one place.

**Alternatives**
A wrapper in each app.

One way to do it is on the branch https://github.com/vultisig/blood/tree/vulti/ui-system, for reference only.

Related: #2553 (following the system's appearance on macOS).

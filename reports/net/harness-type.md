# A Bonjour type of its own for the Swift test harness

`harness-type.patch`, for vultisig/vulti at `3f6bfc16`: `git apply` it in the scratch clone. The harness then announces and looks for `_vbharness._tcp`. Never compiled: there is no Swift here. Read and applied only.

- It is a compile condition, `VULTI_HARNESS`, that `project.yml` and the project file give to the target `VultiHarness` alone, Debug and Release. The apps' code is unchanged: no setting and no variable can move their type.
- Checked here: it applies cleanly at `3f6bfc16`; in `project.yml` one target has the condition; in the project file the two configurations of `org.vulti.harness`. If `xcodegen generate` is run it must give the same.
- Before the first run, on the built program: `strings VultiHarness | grep -c '_vulti\._tcp'` must say 0 and `_vbharness` must be there. If not, do not run it.
- `--auto` is then unseen by the released app, and does not see it. `--probe`, which looks for running apps, finds none any more. `--interop` goes over 127.0.0.1 and does not use the type.

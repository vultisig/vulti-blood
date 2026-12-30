# A Bonjour type of its own for the Swift test harness

`harness-type.patch`, for vultisig/vulti at `3f6bfc16`: `git apply` it in the scratch clone. The harness then announces and looks for `_vbharness._tcp`. The Mac has compiled and run it: 474 ok.

- It is a compile condition, `VULTI_HARNESS`, that `project.yml` and the project file give to the target `VultiHarness` alone, Debug and Release. The apps' code is unchanged: no setting and no variable can move their type.
- Checked here: it applies cleanly at `3f6bfc16`; in `project.yml` one target has the condition; in the project file the two configurations of `org.vulti.harness`. If `xcodegen generate` is run it must give the same.
- To see it in the built program, search the machine code as the Mac did (`../archive/mac/relay-again-3.md`, 1): `strings` is blind to such short texts in Release. The Mac: patched 0 of the released type and 4 of its own.
- `--auto` is then unseen by the released app, and does not see it. `--probe`, which looks for running apps, finds none any more. `--interop` goes over 127.0.0.1 and does not use the type.

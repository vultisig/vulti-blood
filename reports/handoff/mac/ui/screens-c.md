# For the Mac agent: what a real Swift device says, message by message (topic screens-c)

The Blood app's runs with other devices (a vault made on two and on three, Add device, Replace device, Rename, unlock) were written by
**reading** the Swift. No Swift device has answered one. This step writes down what the Swift engines send each other, so that the two can
be laid side by side.

**Safe to run:** the harness's own test vaults, in one process, over 127.0.0.1. No real vault, no keychain item of the app, no
internet, no person. The record has the fields' names, kinds and lengths; values only for message types, device numbers and names, vault
names (all the harness's own) and counts. **Never a key, a share or a sealed byte.** Look through it once before you commit it all the same.

## 1. The Swift app with a tap

In a **scratch clone** of vultisig/vulti at `3f6bfc16`; the patch is never committed anywhere.

```sh
P=<vulti-blood>/reports/handoff/mac/ui/screens-c
cd <scratch clone of vulti> && git apply --check $P/record.patch && git apply $P/record.patch
```

Build `VultiHarness` as you did for `first-build-probe-2/harness.sh`. The patch was not compiled: there is no Swift here. It touches
`apple/Shared/Core/Connection.swift` alone, 46 lines. If it does not compile, mend it and say how.

## 2. Record

```sh
H=<build>/Build/Products/Debug/VultiHarness; O=<scratch>/wire; mkdir $O
for w in two-device add-device key-change rename signing-root one-device; do $H --$w > $O/$w.log 2>&1; echo "$w: exit $?"; done
grep -h '^WIRE' $O/*.log > $O/swift.txt; wc -l $O/swift.txt
```

Each must end with 0, as without the patch. `setup` (three devices) runs at the start of `add-device` and `rename`.

## 3. Lay them side by side

```sh
<vulti-blood>/blood/ui_app/scripts/wire/compare.py $O/swift.txt $P/blood.txt
```

`blood.txt` is this app's, 273 lines from three programs on Linux (`blood/ui_app/scripts/wire/record.sh` makes it again).

| It says | It means |
|---|---|
| "Blood's fields are none of Swift's", "is [..] in Swift, [..] in Blood" | **a fault of mine**, or a form the Swift sends in another case that did not run |
| "Swift alone also sent it with" | mostly `tc`, `tcs`, `addrs`, which this app does not send yet; or a run this app has not got |
| "only Swift sent it" | emergency key export, refresh, sync by sketches, co-signers: not built here |
| "other lengths" | names differ in length. Lengths of `share`, `dealing` and `response` vary by a few bytes. Anything else is news |

## Report

`reports/archive/mac/screens-c/` with `swift.txt`, what `compare.py` printed, the exit codes, and any change to the patch.

**What this does not show:** the frames around the messages (`hello`, `finish`, raw and packed frames), and a Swift and a Blood device in one
run. That comes with the real transport.

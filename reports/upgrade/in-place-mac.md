# The update in place, rehearsed on a Mac

Queue entry 189, 2027-01-01. "Vulti Upgrade Test" (`org.vulti.blood.upgrade`), made-up data only. Released side: tag `v26.9`, renamed, 26.9 (9). Blood side: `vulti-wip/in-place-names-2` at
2d8bdfc34, 26.46 (4465). Both are development-signed test builds, not release builds.

**Result: nothing was lost in what was compared, in either direction, and no vault failed to open.** Logins were compared field by field through the CSV exports; the rest by eye or by bytes, as
said below. All steps are done. Not covered: see the end.

| Step | What was done | Result |
| --- | --- | --- |
| (a) names | `names_test.py`, `scratch.py` | exit 0, 16 checks; exit 0, 46 files, 154 lines, 12 names; no name of the released app in either build |
| (b) 26.9 | built with downloads off, signed, in /Applications | starts; AutoFill and Safari parts listed only after `lsregister -f` and `pluginkit -a` |
| (c) vaults | vault 1: 20 logins and the other kinds; vault 2: 3 logins; a login and a note saved while locked | backups and CSVs written; `snap released` 69 + 28 files |
| (d) Blood over it, not unlocked | started, quit | both vaults offered in their colours, 2 in the inbox; **0 slots touched** |
| (e) opened in Blood | vault 1 with the picture, vault 2 with the QR code | vault 1: 20 of 20 logins identical, and the locked save as the 21st; vault 2: 3 of 3; **1 slot rewritten** in vault 1 |
| (e) saved in Blood | one new and one changed login in each vault | exports differ by those alone |
| (f) 26.9 over it again | both vaults opened | vault 1: 22 of 22 identical; vault 2: 4 of 4. A login saved there: 23 rows, 22 as before |
| (f) Blood once more | vault 1 opened | 23 of 23 identical. Vault 2 was not opened in this last round |
| (g) killed on purpose | `back released`, then `kill -9` at 0.24, 0.51, 1.00, 2.00, 4.00 s after the Touch ID answer, one after another without putting back between | 26.9 then opens vault 1: 20 of 20 as in `before-1.csv`, and the locked save. Files and notes all listed |
| (g) `back released` again | 26.9 opens vault 1 | yes; its CSV was not taken again |
| (h) cleaning up | on the owner's word: Delete vault in 26.9 for each, `in_place.py wipe`, the app, CSVs, backups, keys | Deleting vault 1 left vault 2, which still opened. Nothing of the test is left in the folders looked at; the ids and profiles in the Apple account stay |

Checked in Blood in (e), vault 1: card (its CVV and full number not uncovered), ID with two photos, two Wi-Fi entries, seed phrase, API key, a pasted SSH key (public half equal), labels, text-message
second factor, alternate site, password history, shared and decoy marks, a formatted note, the note saved while locked. Three files of 700 KB, 26 KB and 12 KB exported and equal in every byte; the
fourth, 31 bytes, read on the screen. One-time codes of three kinds (8 digits, 60 s, SHA-256; SHA-512; a code alone) equal to a separate calculation. In 26.9 in (f): card, ID and both photos, and the
list of files and notes.

Password history, asked for by the owner: one login had one old password before the update, and two after its password was changed in Blood. The folders as Blood left them were then opened in 26.9:
it lists both, in the right order, equal in every character to the passwords in the earlier exports. (The CSV does not hold the history.)

## The kills

- At 0.24 s the kill fell inside the writing: one temporary file (`.<name>.blood-tmp-<pid>-0`) lay beside the slots, no slot new, gone or changed. At the next start Blood said "Your last change may not be
  saved. Check it." The next unlock took the temporary file away.
- At 0.51 s the locked saves were taken in and the slot was written. The later kills wrote that one slot again each time.
- The five ran on from one another, so only the first met folders just left by 26.9. 26.9 was asked once, after the fifth; it was not opened after each.
- Only vault 1 was killed in its unlock.

## What `told` said

Names and counts alone. Lines of the extension's copies are left out: every file of theirs is another.

```
released to started: 49 kinds of file written; slots new, gone or with other bytes: 0
started to opened: 32 kinds of file written; slots new, gone or with other bytes: 1
opened to bloodsaved: 39 kinds of file written; slots new, gone or with other bytes: 2   (one in each vault)
bloodsaved to backonold2: 64 kinds of file written; slots new, gone or with other bytes: 2   (one in each vault; 26.9's writing)
released to kill1: 62 kinds of file written; slots new, gone or with other bytes: 0
kill1 to kill2: 28 kinds of file written; slots new, gone or with other bytes: 1
kill2 to kill3, kill3 to kill4, kill4 to kill5: 15 kinds of file written each; slots new, gone or with other bytes: 1 each
```

released to started, without the extension's: `own/agent.sock.lock`, `own/browser.sock.lock`, `own/had-vault`, `group/safari.sock.lock` new; `group/device-name` other bytes.
In "started to opened" the other 11 slots were written again with the same bytes, and the 5 files of the inbox are gone, as they should be.

## Found on the way

1. **`in_place.py back` stops half way on a Mac.** The group's folder holds a link of the system's own (`Library/Application Scripts/...`); `back` follows it, and in the snapshot it points nowhere:
   `shutil.Error ... No such file or directory`. What was there had been moved aside and nothing was lost. With `symlinks=True` in that `copytree`, as `copy` has it, `back released` and a new snapshot
   gave 0 kinds written. Mended in scratch only:

```diff
-                if p.name != ".com.apple.containermanagerd.metadata.plist": (shutil.copytree if p.is_dir() else shutil.copy2)(p, now / p.name)
+                if p.name != ".com.apple.containermanagerd.metadata.plist": (shutil.copytree(p, now / p.name, symlinks=True) if p.is_dir() else shutil.copy2(p, now / p.name))
```

2. 26.9 keeps only the first letter of a secret key that is typed by hand (pasting is whole). Blood keeps it all.
3. 26.9's import drops the query of a login's address ("?next=..."): one of the 20. So it was lost before the update, not by it.
4. The device's name: Blood writes the part after the "@" alone, 26.9 writes its own again.
5. Blood asks for the Documents folder at an export; 26.9 was not seen to. "Have a code? Use it" in Blood opens the camera at once.
6. 26.9's search does not find a card by its brand, though the title shows it. Not tried in Blood.
7. A vault's colour: no setting for it found on the pages of Blood that were opened. Blood's window title is "Vulti Blood" in this build.
8. At Blood's home page with the front vault changed, the lines under Unlock move, and "Needs your key" is at times cut off at the window's lower edge.
9. An open "CSV saved" window in 26.9 refuses a quit ("User cancelled"); the snapshot `backonold` was therefore taken of a running app, is not used here, and was taken again as `backonold2`.

10. After Delete vault for both, 26.9 leaves ten files in `homes/0/slots` and a `no-vault` mark. Not looked into: it may be meant so.

## Not covered

- A passkey: left out on the owner's word. So neither its keeping nor its use is shown.
- AutoFill in Safari, and Get from the home page.
- A picture inside a note; the SSH agent's setting; the generator's and the breach check's settings.
- A second device; release signing; an update through the real installer (the app was put in place by copying).
- Vault 2 in the last round of (f) and in (g).

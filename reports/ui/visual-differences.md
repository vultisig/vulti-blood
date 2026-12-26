# Differences from the Swift app that are let stand (decision 39)

Only the coordinator adds rows. A difference between the Blood screens and
the Swift app that is not here is a fault. "Proposed" rows wait for the
owner's word.

| # | What differs | Swift app | Blood app | Why | State |
|---|---|---|---|---|---|
| 1 | A revealed password field | An ordinary text field: copy, cut, undo, drag and input methods work, no secure keyboard input, VoiceOver can read it (the last from memory, not tried) | Still a secret field: none of those, secure input stays on; the copy button is the way to copy | Stricter on purpose: the revealed text never enters the system's text machinery | Proposed 2026-12-26; the owner decides whether a revealed password may be copied by hand |
| 2 | Length of a secret value | No limit in the form | 1 MiB (1,048,576 bytes); a longer value is refused with a message and nothing is shortened; a stored longer value is shown read-only and saved whole | The secret store is one wiped block of fixed bound | Proposed 2026-12-26 |
| 3 | "Open site" | Opens whatever address the item holds | Opens http and https addresses only | Another scheme would start another program from a stored value | Proposed 2026-12-26; the owner decides: keep, or match the Swift |
| 4 | A private key of several lines being edited, and VoiceOver | After "Reveal to edit" the whole key is handed to VoiceOver | The editor says "Private key, secure text field" and nothing more, also while typing; on the item's page Reveal speaks the key, and Copy works | The editor's text stays in the wiped store and out of the accessibility tree | Proposed 2026-12-26; a blind person cannot proofread while typing: the owner decides |
| 5 | Rename vault on a device that takes part | Writes over whatever its slot of the new name holds (Storage.swift:768); only the host checks | Refuses before anyone writes; same messages | Never write over stored data unchecked | Proposed 2026-12-26 |
| 6 | Mouse selection after a double click | Dragging extends word by word | Dragging extends letter by letter | Small; not yet built | Proposed 2026-12-26; may be mended later |
| 7 | The lookup limit ("Get" while locked) when its state cannot be read | An unreadable state counts as a full allowance (GetThrottle.swift, `current()`) | The lookup is refused for a minute when the clock or the keychain does not answer, or the state cannot be kept | A rule that protects does not open when it cannot read its state | Proposed 2026-12-26 |
| 8 | The relay identity when the keychain does not answer at the start | The identity made for that run is kept | It is used for that run and not kept, so it cannot take the stored one's place | Never write over stored data unchecked | Proposed 2026-12-26 |
| 9 | Save pressed again after the disk refused a save | Each press makes another entry (AppModel.swift:2332-2343 with `EntryForm.save`; read, not run) | The form goes on as an edit of the first entry | The Swift's is a fault; not copied | Proposed 2026-12-26; also on the owner's list as a fault of the released app |
| 10 | Delete vault pressed in the decoy | Removes EVERY vault from the device, on purpose (AppModel.swift:3391, Storage.swift:787-798, docs/SPEC.md 6.32, DecoyTest.swift:145-151) | Removes the decoy only; nothing of the main vault is touched, so a vault is still seen to be there | Interim (main `88a8c303`): the session would not build a deletion of a real vault without the owner's word | OPEN, the owner decides: (a) as the Swift, or (b) keep the main vault and change the SPEC. Until then (b) |

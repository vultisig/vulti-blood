# Phone and watch: how it has to be

The one place for it, both pairs alike (iPhone and Apple Watch; Android and Wear OS). Every page is judged by this table. Owner's words: "it should just work. Minimal taps, minimal anything."

Rules for every row: one thing to do on a page, one sentence, one button. Never an end without a next step. What the system forbids is said here and not on a page. The picture key and the code stand there from the first moment.

| # | Step | What the person sees and does | Taps: phone, watch | Who | Version |
|---|---|---|---|---|---|
| 1 | Install | iPhone: the watch app comes with it. Android: one press opens the watch's own store page (once the watch app stands beside the phone's in the same store listing) | 0 or 1, 0 | local agents | 27.16 |
| 2 | Add | After an unlock the phone offers the watch it sees: "Unlock with your {watch}?" [Turn on]. The watch buzzes: "Now unlocks {phone}" [Undo]. The system's permissions are asked for there, once | 1, 0 | networking session (phone); Wear session, local iOS agent (watch) | 27.16 |
| 3 | Unlock | Opening Vulti starts it, without a button; the phone's own check; the watch says "{phone} is asking to unlock" [Unlock]; open | 0, 1 (0 with Vulti open on the watch) | Wear session; local iOS agent | 27.15: one press; 27.16: starts by itself |
| 4 | It can't help now | One line that says what to do ("Put your watch on", "Unlock your watch", "Bring your watch closer", "Turn on Bluetooth"). It goes on by itself once that is done | 0, 0 | networking session | 27.16 |
| 5 | A code, on the phone | The same: "{phone} is asking for a code" [Send code] | 0, 1 | as 3 | 27.15 |
| 6 | A computer asks | Phone and watch both ask; the first answer counts, the other notice goes | 1 in all | Wear session; Apple Watch session | 27.16 |
| 7 | Lock | From the watch too | 0, 1 | Wear session; Apple Watch session | 27.17 |
| 8 | Inbox, Settings | One line for this phone's own watch; a fault there has one button. Others: "Other watches (n)" | 0 | local agents ("own watches") | 27.15 or 27.16 |
| 9 | Remove | That watch alone. "Removing {A}. {B} stays." | 2, 0 | members session | 27.16 |
| 10 | After a key change | The staying watches are set up again by themselves when they next meet their phone; at most one press | 0 or 1, 0 | members session | 27.16, or 27.17 |
| 11 | Watch reset, app deleted | The phone notices that the watch doesn't know it any more and offers row 2 in place of an error; the old record goes at the person's press, never by itself | 1, 1 | members session | 27.16 |
| 12 | New watch, new phone | As row 2 | 1, 1 | as 2 | 27.16 |
| 13 | Update, restart | Nothing | 0, 0 | upgrade session; Apple Watch session (tests) | tests now |
| 14 | The watch app | One page: "Ready to unlock {phone}". Above it "Allow notifications" and "Add as complication" until they are done | 0 | Wear session; local iOS agent | 27.15, 27.16 |

**For every row:** the phone tries again by itself as long as the page is on, by all ways side by side, and never shows a try that failed, only what the person can do. Never a grey button, never "didn't answer". One check of the face or finger for an unlock, none after it where secure allows it. The link stands before it is needed. Adding needs the phone's press alone; the watch buzzes "Now unlocks {phone}" [Undo] (secure: yes; the question stays only where the watch already helps another phone).

**When the watch is asked:** opening Vulti brings up the link without a sound and holds it as long as the page is on; the one notice goes out after the name and the face, finger or PIN. No early notice. It stands for 2 minutes after the check, by a time that the ask carries, and goes at once on cancel, Lock, an answer another way, the app left, the watch off the wrist or locked. One buzz. A press holds 30 s, once, for the pinned phone and that kind of ask, and only while the phone still waits; else "Request ended". A swipe is the no to the whole ask. The phone shows that it waits, with Cancel. Broken copies: a notice that outlives its time; another phone's ask taken by the press; a press used twice.

**The locked page names no watch:** its button is "Unlock" alone for every vault; then the name, then the check, then "Asking your watch" or the picture key's page. The Inbox's connection says "Connected" or "Not connected" while locked, the name once the vault is open.

**The Apple Watch and its face:** whether a notice reaches a closed watch app without Vulti on the face is being tried. Until then the complication is offered and is no condition: "Ready" isn't withheld for it.

**Limits, secure's:** finding and linking without an end while the page is on; all asking ends 2 minutes after the person's check on the phone, then "Try again"; one notice for a press; one check of face or finger counts for 2 minutes, but an emergency key, an export, a backup, adding or removing a device always have their own.

**What a system forbids:** a fresh Wear OS app must be opened once by hand before Android lets it hear anything; without Google's Wear services the phone sees a paired watch, not whether Vulti is on it; an app that was deleted can't say so, only a new one from the same watch tells. A closed Apple Watch app can't measure how near the phone is (Apple wants the app in front), so the Apple pair needs the one press unless Vulti is open on the watch. Wear OS has no call that puts a complication on a face. A phone can't tell "watch off" from "Vulti missing there": one line for all. A closed watch that is locked or off the wrist answers nothing at all: after about 5 s the phone says both, "Put your watch on and unlock it", and goes on by itself. An open one says why (`"why"`: wrist, locked, closed, press).

**Done** means, row by row: pictures of each page on both pairs, the taps counted, a test. Row 3: from opening to open under 2 s in 9 of 10, and 50 in a row without a failure, worn and near. The phone measures it itself (a local log line, no name, no vault).

**No press on the watch (decisions 130, 133):** the vault's name is typed on the phone as always, then after the face or finger there, a watch that is worn, unlocked and near opens the vault, and gives a code that the phone itself shows, with a buzz and "{phone} unlocked" [Lock]. A computer's ask, an export, a key change, a new device: always a press. Row 3 and 5 then read "0, 0". Comes after the one press, at the security session's yes; where a system can't do it with the app closed, the one press stays.

## Look

- **Watch:** one sentence of at most 28 characters, no title over it, no description under it; a button of one or two words. **Phone:** one line, one button. The same in every language, measured on the smallest watch.
- **Icon first:** the page is understood without its words.
- **Colour says the state,** the same on phone, watch, face and notice: gold: Vulti and the one press; green: open, ready; amber: needs you; grey: out of reach; red: Lock, Remove. The icon differs too, never the colour alone.
- **A haptic each** for asked, open, no.
- Asking is a ring round the lock; open is the lock that springs. No spinner with a sentence.

## What is missing has a button where it is missing

Gone by itself once done; one press does it, or opens the very setting.

| Missing | Button | Where |
|---|---|---|
| The watch app | Install | phone |
| The watch in the vault | Turn on | phone |
| Notifications | Allow | watch (and phone) |
| Bluetooth, nearby | Turn on | phone |
| Complication or tile | Add | watch |
| A newer watch app | Update | phone |

**Bundling:** the iPhone app brings the watch app. Wear OS has none: only the store puts an app on the watch, so "Install" has somewhere to lead once the watch app stands beside the phone's in the same listing (today it names phones only); publishing is the owner's. Until then: one line and another way in, no button.

## No dead end: the hard rule

A page where something is wrong has all four, or it isn't released: what is wrong in one line; the button that mends it or opens the very setting; it tries again by itself meanwhile; another way in, [Picture key] or [Other device], from the first moment.

| What is wrong | Line | Button |
|---|---|---|
| Not worn | Put your watch on | (by itself) |
| Locked | Unlock your watch | (by itself) |
| Too far | Bring your watch closer | (by itself) |
| Off or away | Can't reach your watch | Picture key, in gold |
| Bluetooth off | Turn on Bluetooth | Turn on |
| Not allowed: nearby, network, Bluetooth | Let Vulti find your watch | Allow; refused before: Open settings |
| Notifications off | Your watch can't alert you | Allow |
| App missing, too old | Install (or update) Vulti on your watch | Install, Update |
| Reset, or left out by a key change | Set up your watch again | Turn on |
| No watch paired | Pair a watch first | Pair a watch |
| Declined | Declined on your watch | Ask again; never by itself |
| Asking over after 2 minutes | Ask your watch again | Try again |
| Adding broke off | Not finished yet | Continue, from the same point |
| Picture key lost | Use another device | Other device |
| Nothing known fits | Something is in the way | Fix it: checks each of these, mends what it can, shows the first that is left |

**Tests:** each case brought about, its button pressed, the vault opens; and one check that no such page is without a button and another way in. A line names a cause only if the link or the system has said so, never as a guess. The pages are alike for every vault.

**A watch that was lost or left out, before a locked vault:** no watch can be added there, so gold is [Picture key]; right after that unlock Vulti offers by itself "Unlock with your watch?" [Turn on], one press. The phone keeps, beside its own watches, that one was lost.

## Without a press on the watch: the rules to build by

1. **The watch keeps the switch and decides,** the phone only asks. What doesn't fit gets the notice with its button, never silence.
2. **An optional field `"free":1`** in `cosign_unlock` and `cosign_code`, in the sealed session: the phone says it only after face or finger (not its PIN) at that press or within 2 minutes with the app in front, and for a code only when this phone itself shows it. Missing, as from every older phone: the press. An older watch ignores it.
3. **The watch:** worn without a break since its last unlock by its code; not in do-not-disturb, sleep or bedtime mode; the wrist turned: between the link and the answer, in the last 10 s at most, the direction of gravity changed by 15 degrees and held for some tenths of a second (sensor on only while the link stands, nothing kept). Where one of the last two can't be read, the other alone; where neither can, the press.
4. **Nearby:** the strict strength, one fresh check for each ask, no second by itself.
5. **12 in an hour,** unlocks and codes together; any touch for Vulti on the watch sets it back. Two refused in a row: the press.
6. **Switched on** in the same press as adding, with one line: "No tap needed on the watch. Bluetooth only guesses how near it is.", and a way to leave it off. For a watch that helps already: one offer after an unlock that it gave. The watch buzzes [Undo] and writes it down. An update alone switches nothing on.
7. **The buzz always,** "{phone} unlocked" [Lock]; notices off: on Wear OS the buzz alone is enough; no buzz possible: the press. [Lock] locks the phone's vault and switches this off. `cosign_lock`: only in the pinned session, no field read, it can only lock, also an opening still on its way; the watch switches itself off first, heard or not.
8. **The share** is read after all of these and wiped after the answer. Every vault alike, the field and the pages too.

Tests, each with a broken copy: switch off; off the wrist; locked; too far; PIN; do-not-disturb; still arm; the 13th; two refused; no buzz; the field missing, with older phones and watches both ways; a code not shown by this phone; the same trace for every vault; [Lock] and [Undo].

**The walk before it is released,** ten minutes, a real pair, a test vault, a test build: ten tries each at arm's length, 3 m, the next room with the door shut, another floor; five with the arm still, five in bedtime mode. Next room and floor: never open. Still arm and bedtime: the notice every time. A touch between the places sets the number per hour back. The test build's log holds place, strength or distance, yes or no, nothing else, and is gone at the end. Again after any change to the strength or the nearby check.

## How often a watch may notify: one rule for both

- One ask is one notice, counted as it is shown. Not counted: one that ended because the watch was taken off or locked, and its coming back.
- A yes that was given (the vault opened, the code sent) or opening Vulti on the watch sets the count back to nothing.
- Three counted within ten minutes: five minutes of silence. Three more within ten minutes after that: an hour, until it is set back. Never a silence without an end.
- Silence is no notice and no buzz, nothing else: the open app answers as always.
- The phone is told, says "Open Vulti on your watch" and asks by itself once it is open. The phone's own count follows the same rule.
- Released only after ten unlocks one after the other, the watch app closed: ten notices, ten presses, ten opened.

Title: [ui.desktop] Notifications at a set time
Labels: enhancement

**Problem**
`notify` shows a notification now. An app that is not running cannot remind anyone tomorrow. Read on 0.0.25 (427981f4) and dev (fa9bf527).

**Proposed behavior**
`schedule(id, note, at)` and `unschedule(ids)`, on macOS over `UNCalendarNotificationTrigger`. Where the system has nothing like it, `Unsupported`.

**Alternatives**
A helper program that stays running for this alone.

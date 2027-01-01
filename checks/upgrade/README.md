# Released versions and Blood on the same vaults

Report: `reports/upgrade/report.md`. Test vaults only; nothing here reaches another machine.

    checks/upgrade/setup.sh W                                       # once: four released versions, 3f6bfc16, the Blood core (30 min, 12 GB)
    checks/upgrade/run.sh W upgrade v26.6,v26.9 101-110 25          # versions, seeds, logins: open, compare, write, go back
    checks/upgrade/run.sh W logs v26.9,blood,v26.9 10001-10100      # a device each: random changes, messages lost, doubled, out of order
    checks/upgrade/run.sh W flows v26.9,blood 1-20                  # setup, unlock, key, replace, rename, over connections that are cut
    checks/upgrade/run.sh W kinds v26.9,blood 1-4                   # picture key, backup, passkey, member
    checks/upgrade/run.sh W large v26.9 10000
    checks/upgrade/broken.sh W NEW [name ...]                       # mistakes in the core, which must be seen
    checks/upgrade/broken_app.py WORKSPACE NEW                 # mistakes in the app, which its tests must see
    checks/upgrade/run.sh W folders W/folders v26.6,v26.7,v26.8,v26.9 5 25   # a released vault's files under Apple's names, five layouts and six more
    checks/upgrade/run.sh W desk W/desk v26.6,v26.7,v26.8,v26.9 5 25         # the same, written by the released desktop app's own store
    checks/upgrade/app.py APPLE_UI W/folders NEW W apple        # in place and back, by the Blood app itself; needs segno
    checks/upgrade/app.py DESK_UI W/desk NEW W desk

    checks/upgrade/installed.py OLDER_UI NEWER_UI DIR NEW [apple]   # an older build of ours made the vault, a newer one is installed over it; DIR: what move.py left in NEW/run

    checks/upgrade/first_start.py APPLE_UI W/folders NEW W apple   # what an update writes into a released store, and when; the way back from each step; DESK_UI ... desk
    checks/upgrade/spoil.py APPLE_UI W/folders NEW W apple         # the update broken on purpose: killed, a full disk, a damaged slot
    checks/upgrade/scratch.py CLONE NEW [--number N]           # the released app as "Vulti Upgrade Test"; names_test.py CLONE; phone_names_test.py NEW (the iPhone's); in_place.py, on a Mac

    checks/upgrade/older.py DESK_UI W/desk W NEW [versions]     # a vault whose only key is its picture (decision 81): a released version opens and saves it; then ours, and a backup of it on a new device

`move.py`, `installed.py` and `older.py` walk both kinds of key pages: with a code and its passphrase, and with the picture alone (`alone` in move.py looks which a program has).

The programs that run against a released device, in a network of this machine alone (`T`: the folder of libtailcat.so and tailcat-peer):

    checks/upgrade/no_folder.py APPLE_UI FOLDERS NEW      # the iPhone's first start by which of its two places are there: the vault, welcome, or neither (FOLDERS: run.sh folders)
    GO_LIB=$T checks/net/libtailcat/live.sh $T/libtailcat.so $T/libtailcat.so $T/tailcat-peer NEW with python3 $PWD/checks/upgrade/TOOL ...
        move.py  VULTI_UI W v26.9 NEW/run               # a vault moves across and back: backup with the kit, Add device, files
        large.py VULTI_UI W v26.9 NEW/run 10000 [released]
        reach.py VULTI_UI W v26.9 NEW/run tailcat tailcat,tailscale,local     # each way there is, the released device showing the codes with `hosted`
        silent.py VULTI_UI W NEW/run FIRST SECOND 4      # FIRST, SECOND: app or v26.9; every connection goes silent: how long until both are level again
        two.py  APPLE_UI W v26.9 NEW/run                # two vaults, both on one released device (26.7 on) and both in the app
        codeless.py VULTI_UI W v26.9 NEW/run             # a vault with its picture alone beside a released version
        share.py GOT_UI W v26.9 NEW/run [case ...]       # another person takes a share by scanning, both ways; saves that wait; GOT_UI: a build with got.patch
        NEW=NEW W=W long.sh GOT_UI v26.9 [30]            # for every change of what goes over the link: so many logins saved, changed, deleted each way, a lock, again; 26.7 and 26.9; 2.5 or 6 minutes
        share_many.py VULTI_UI W v26.9 NEW/run out|in|ours 200 [relay]   # the same share again and again: what the sharer's page came to, and how soon; 4 s each

`VULTI_UI` is the app as `blood/ui_app/workspace.sh` makes it, `blood build app.main --release`. `APPLE_UI` is that with `apple.patch` on `app/main.blood` (patch -p0 in the
workspace): the test driver's disk is `<folder>/own` and `<folder>/group`, found by `app.places.select_home`. `DESK_UI` with `desk.patch`: the released store under its own
names, by `app.released`. No program that ships reads a released app's store.

Versions: `v26.6` to `v26.9`; `pin`, 3f6bfc16 with its Rust; `blood`, 3f6bfc16's Kotlin over the Blood core. With `pin` in the place of `blood` one sees whose a difference is.

| | |
|---|---|
| `Driver.kt` | compiled once with each version's own engine and engine-test; only Java types cross (`Side.java`) |
| `Upgrade.kt`, `Mixed.kt`, `Kinds.kt`, `Folders.kt`, `Reach.kt`, `Serve.kt` | the controller, one process, a class loader for each version |
| `Two.kt` | a released device with its two homes, compiled into the driver of 26.7 and later |
| `Net.java` | the local network, with connections cut at a random byte |
| `clock.c` | the time of day as the controller says: two versions open a vault in one instant |

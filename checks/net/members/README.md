# Shared once, found by all

A vault on several devices is shared once, by a code, from one of them. Does the other person's device, or a bot, come to every other device of the vault by itself, and do they know it?
Whole apps, each in a network namespace of its own on one machine; test vaults alone; nothing leaves it. Needs root and iproute2, and segno for Python.

    . /opt/vt-gate/env.sh                                                  # checks/ci/tools.sh: the pinned compiler
    blood/ui_app/workspace.sh W $PWD/checks/net/members/follow.patch $PWD/checks/upgrade/got.patch      # and off.patch for the switches as a release build has them
    (cd W && blood build app.main --release -o APP)
    checks/net/members/fleet.sh V26.9 CORE.so LIBTAILCAT.so JMDNS.jar SLF4J.jar FLEET                    # a released 26.9 device, a process each
    checks/net/members/agent269.sh V26.9 CORE.so LIBTAILCAT.so JMDNS.jar SLF4J.jar AGENT                 # the released vulti-agent
    VB_AGENT_TRIAL=1 harness-agent-net/build.sh OURS/vulti-agent LIB.a                                  # our vulti-agent, with what a test sets; without the word it knows none of it
    APP=... FLEET=... AGENT=... TOOLS=... LIBS=t python3 checks/net/members/found.py NEW ooo o far found

`V26.9`: a checkout of that tag of vultisig/vulti; `CORE.so`: its `vulti-ffi`, `cargo build --release --locked`. `LIBTAILCAT.so`, `tailcat-peer`: ../tailcat-peer/README.md. `iroh-relay`: ../iroh/README.md.
JmDNS 3.6.5 and slf4j-api 2.0.13 are Maven Central's. Owners, guest, network and cases: the head of found.py. Results: `reports/net/members.md`.

| | |
|---|---|
| `found.py` | the network, the devices, the cases; a line for each thing waited for |
| `follow.patch` | our app's test driver: its script grows while it runs, and it says with the time whom it is connected to and whom it knows, by numbers alone |
| `Fleet.kt` | 26.9's own engine with its own mDNS and tailcat, told what to do from outside; its keys are in software and its store is in memory |

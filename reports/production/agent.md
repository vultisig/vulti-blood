# vulti-agent as a package

`release/build.sh agent-linux-x64 OUT`, `agent-linux-arm64 OUT`: `vulti-agent-linux-<arch>.tar.gz`, one folder `vulti-agent/` with `bin/vulti-agent`, as the released app's has it, so the app's setup text holds. One program of Blood's, no Java, nothing beside it but the licences.

**27.10, held until the apps' 27.10 is handed out.** No cryptographer has read it. The sums stand in `TEST-NOW.md` from the day it goes out.

| | tar.gz |
|---|--:|
| released 26.9, linux-x64, put together from its source | 40,282,772 |

Built on two machines, the same bytes. The packed programs of 27.9 (`952ed2430`, the same program but for the number) with an owner's app on one network (`checks/net/members/found.py`): x64 with a 27.9 and with a 26.9 owner, and a folder of 26.9's taken over and given back; arm64 under qemu with both owners; 0 wrong. The 27.9 owner was an app built from `0b8546b1b`, before the last changes. Not tried: the packed programs over tailcat or iroh (trial builds of the same source were), a real arm64 machine.

- It needs glibc 2.34 or newer: Ubuntu 22.04, Debian 12, RHEL 9.
- Held by the build: the version it says, the notices against what is linked, no test switch, no switch of the runtime heard, no crash text, the C library alone, and a start: `status`, and `mcp` with its tools (arm64 under qemu).
- The released app's releases also carry macos-arm64, macos-x64 and windows-x64; ours has none of them yet.
- The app's page "Grok bot / remote" names the released app's download. It changes on the day this one is published.

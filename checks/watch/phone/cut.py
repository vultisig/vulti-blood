#!/usr/bin/env python3
"""cut.py <CosignOwner.swift> <CosignPhone.swift>: the released app's other device and its asker, for checks/watch/phone.sh.

CosignOwner.swift stands on the app's files, hub and vault. The parts that make and read the messages are taken as they are, by the
lines that begin and end them; one that is not there stops this. Their channel, link and vault are stand-ins (Stand.swift)."""
import re, sys
from pathlib import Path
s = Path(sys.argv[1]).read_text()
def between(start, end):
    if s.count(start) != 1: sys.exit(f"cut: {start!r} is there {s.count(start)} times")
    a = s.index(start); b = s.index(end, a)
    return s[a:b + len(end)]
out = ["// Cut out of the released app by cut.py: not to be changed.\nimport CryptoKit\nimport Foundation\n",
    between("struct CosignerEntry: Equatable", "\n}\n"), between("enum CosignerBook {", "\n}\n"), between("enum CosignAsk {", "\n}\n"), between("final class CosignLinkHelp:", "\n}\n"), between("enum CosignSurvivor {", "\n}\n"),
    "enum CosignHost {\n" + between("    private struct Helper: Sendable {", "\n    }\n") + between("    private static func linked(", "\n    }\n")
    + "    static func scanned(other: SecureChannel, otherId: UInt8, stored: StoredVault, id: UInt8, seed: Data) async throws -> Helper {\n"
    + between("            try other.send([\"t\": \"cosign_request\"", "failed: { other.fail($0.reason) })") + "\n    }\n}\n"]
asking = out.pop(3)
if not asking.startswith("enum CosignAsk"): sys.exit("cut: another part")
t = "\n".join(out).replace("private struct Helper", "struct Helper").replace("private static func linked", "static func linked")
# What asks the watch keeps its own channel.
s = Path(sys.argv[2]).read_text()
print("enum CosignPhone {\n" + between("    static func pieceId(", "\n    }\n") + "}\n")
print(t.replace("SecureChannel", "Fake")); print(asking)

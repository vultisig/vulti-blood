"""Project each pinned pairing method onto its directional counter."""
import hashlib
from pathlib import Path
import re
import sys

root, out = map(Path, sys.argv[1:])
source = (root / "blood/pairing/pairing.blood").read_text()
last, = re.findall(r"^const LAST: u64 = 18446744073709551615$", source, re.M)
body = ["namespace vproof", "", last]


def project(method, direction, signature, outcome, digest):
    start = source.index("pub fn Session." + method + "(")
    function = source[start:source.index("\n}", start) + 2]
    if hashlib.sha256(function.encode()).hexdigest() != digest:
        sys.exit(f"Session.{method} changed. Review counter projection before updating.")
    state = f"s.{direction}.counter"
    if function.index(f"if {state} == LAST {{ fail .Malformed }}") >= function.index("try { std.crypto."):
        sys.exit(f"Session.{method} must reject exhaustion before AEAD.")
    body.append(f"fn {signature} -> u64 {{")
    # Preserve the order of the guards and of the AEAD call. Failure
    # projects to the old counter, successful assignment to its RHS.
    for line in function.splitlines():
        line = line.strip()
        if line.startswith("if "):
            guard = line.split(" { fail .")[0]
            guard = guard.replace(state, "counter").replace("ciphertext.len()", "size")
            body.append(f"    {guard} {{ return counter }}")
        elif line.startswith(f"try {{ std.crypto.chacha20_poly1305_{method}_into("):
            body.append(f"    if !{outcome} {{ return counter }}")
        elif line.startswith(state + " = "):
            body.append("    " + line.split(" = ")[1].replace(state, "counter"))
    body.append("}")


project("open", "recv", "receive_step(counter: u64, size: u64, authenticated: bool)",
        "authenticated", "32936bf9aba67d2eb9506d90acc00e08bbe49fff261376efbdeda7b63a11f282")
project("seal", "send", "send_step(counter: u64, sealed: bool)",
        "sealed", "c415dea3e198d2d290d3c4359f5ae8b5d231ecf7b78b50b83ae17012deab7dc1")
(out / "apps/vproof/body.blood").write_text("\n".join(body) + "\n")

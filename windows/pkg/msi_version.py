"""The version inside an MSI. Windows Installer takes at most 255 in the second place, and our number there goes up with every build: from 26.256 on the MSI itself
says 26.255.256, which sorts above every one before it. A person reads 26.256 in the app, the EXE and the files' names; msi.py and release/check.py ask here."""
import re


def inside(version):
    if not re.fullmatch(r"\d+(\.\d+){0,2}", version): raise ValueError(f"{version} is no version of an MSI")
    n = [int(x) for x in version.split(".")]
    if len(n) == 2 and n[1] > 255: n = [n[0], 255, n[1]]
    # With a third number of its own there would be no place left for the second.
    if n[0] > 255 or len(n) > 1 and n[1] > 255 or len(n) > 2 and n[2] > 65535: raise ValueError(f"{version} is no version of an MSI")
    return version if len(version.split(".")) == len(n) else ".".join(map(str, n))

#!/usr/bin/env python3
"""Fails if one side of a handshake leaves a secret in the memory of the Blood
side (`secrets residue`, whose controls must find what they plant).

    python3 -I harness/pairing/tools/residue.py <the secrets program>"""
import re, subprocess, sys
said = subprocess.run([sys.argv[1], "residue"], capture_output=True, text=True, check=True).stdout
parts = dict(re.findall(r"^(\w+, \w+):(.*(?:\n    .*)*)", said, re.M))
bad = 0
for side in ["offer", "initiator", "refused", "answer", "responder"]:
    assert "nothing found" in parts[f"{side}, none"], "the harness itself leaves something"
    assert "places" in parts[f"{side}, kept"], "the search finds nothing where something is"
    left = parts[f"{side}, blood"].strip()
    print(f"{side}: {left}")
    bad |= left != "nothing found"
sys.exit(bad)

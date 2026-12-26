#!/usr/bin/env python3
"""The file residue_log.c reads: residue_opening.py's (the vault's keys, a password, a code) and what else an
entry has that is secret. Made up: nobody's.

  residue_log.py > file"""
import sys
sys.dont_write_bytecode = True
from residue_opening import plain

plain("short,password", b"sixteen letters!")              # Lies in the entry itself, not in a block.
plain("short", b"sixteen letters!")
for name, text in (("notes", b"notes that nobody but the owner reads"), ("earlier", b"the password there was before this one"),
                   ("field", b"4000 0012 3456 7899 made up by us"), ("filekey", b"9f8e7d6c5b4a39281706f5e4d3c2b1a0"),
                   ("saved", b"a password that a locked phone saved"), ("newer", b"another password, of another device")):
    plain(name + ",start", text[:16]); plain(name + ",end", text[-16:]); plain(name, text)
passkey = bytes((7 * i * i + 13 * i + 5) & 255 for i in range(32))
plain("passkey,start", passkey[:16]); plain("passkey,end", passkey[16:]); plain("passkey", passkey)

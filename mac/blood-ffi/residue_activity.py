#!/usr/bin/env python3
"""The file residue_activity.c reads: residue_opening.py's (the same draws, up to
the vault secret m), and the same patterns of the vault's decoy, whose secret is
made of m; the two keys an open session derives for activity; a site and a
device's name, which are private though no key.

  residue_activity.py > file"""
import hashlib, os, runpy

o = runpy.run_path(os.path.join(os.path.dirname(os.path.abspath(__file__)), "residue_opening.py"))
plain, scalar, hkdf, to_scalar, m, P = (o[n] for n in ("plain", "scalar", "hkdf", "to_scalar", "m", "P"))


def two(name, b): plain(name + ",start", b[:16]); plain(name + ",end", b[-16:])


d = hkdf(m, b"vulti/decoy/v3", 32)
two("decoy.m", d)
for name, label, n in (("author", "author-key", 32), ("codes", "code-piece-key", 32), ("entry.kem", "entry-kem", 64), ("retire.pq", "retire-pq", 32)):
    two("decoy." + name, hkdf(d, b"vulti/" + label.encode() + b"/v3", n))
scalar("decoy.entry.ec", to_scalar(d, b"vulti/entry-key/v3"), P)
scalar("decoy.retire.ec", to_scalar(d, b"vulti/retire-ec/v3"), P)
author = hkdf(m, b"vulti/author-key/v3", 32)
for label in ("copy", "fill"): two(label, hashlib.sha256(b"vulti/activity/" + label.encode() + b"/v1" + author).digest())
site, name = b"a-site-that-no-one-visits.example", b"a member that no one has met yet"
plain("names.site,text", site[:16]); plain("names.site,tail", site[-16:]); plain("site", site)
plain("names.name,text", name[:16]); plain("names.name,tail", name[-16:]); plain("name", name)

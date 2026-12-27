#!/usr/bin/env python3
"""overlay.py SDK_INCLUDE...  > overlay.yaml   the SDK's headers under any spelling of their names, for clang on a system that tells Windows.h from windows.h"""
import json, os, sys
def node(d):
    return [{"type": "directory", "name": e.name, "contents": node(e.path)} if e.is_dir() else {"type": "file", "name": e.name, "external-contents": e.path}
            for e in sorted(os.scandir(d), key=lambda e: e.name)]
print(json.dumps({"version": 0, "case-sensitive": "false", "roots": [{"type": "directory", "name": os.path.abspath(d), "contents": node(d)} for d in sys.argv[1:]]}))

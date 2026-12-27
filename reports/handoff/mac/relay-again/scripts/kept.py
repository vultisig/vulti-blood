"""kept.py VAULT show | set REGION.json MAPURL : the relay a probe device keeps. Never prints a key."""
import json, sys, glob, os
d = f"MAC3/e15/vaults/{sys.argv[1]}/mac-secrets/"
f = next((d + n for n in os.listdir(d) if bytes.fromhex(n).decode() == "tailcat.identity"), None) if os.path.isdir(d) else None
if not f: print("no identity yet"); sys.exit()
j = json.load(open(f))
if sys.argv[2] == "set": j["region"] = json.load(open(sys.argv[3])); j["region_map"] = sys.argv[4]; json.dump(j, open(f, "w"))
r = j.get("region") or {}; m = j.get("region_map")
print("kept: region", r.get("RegionID"), r.get("RegionCode"), "| relay", [n.get("HostName") if n.get("HostName") != "127.0.0.1" else "this Mac" for n in r.get("Nodes") or []], "| map", m if m and "tailcat.dev" in m else "the test's" if m else None)

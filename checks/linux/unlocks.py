"""The unlock with a second device, over and over: each of the two asks the other in turn. How many hang, and how long the others took.
  /usr/bin/python3.12 unlocks.py INSTALLED [x11|wayland] [times]     Makes its own vault, as pair.py."""
import os, sys, time
N = int(sys.argv.pop(3)) if len(sys.argv) > 3 else 100; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
src = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "pair.py")).read(); exec(compile(src[:src.index("def sync():")], "pair", "exec"))
def many():
    took = []; hung = []
    for i in range(N):
        P, Q = (A, B) if i % 2 == 0 else (B, A)
        for d in (A, B): d.lock()
        P.tap("Unlock"); P.tap("Vault name"); P.type(NAME); P.tap("Unlock"); P.says("Scan with your other device", 20); Q.says("Choose image", 4) or Q.tap("Scan"); time.sleep(.3); Q.scan(P); t = time.time()
        if P.says("Lock", 60) and Q.says("Lock", 30): took.append(time.time() - t)
        else:
            hung.append(i); print("      hangs:", i, P.names()[2:8], Q.names()[2:8], flush=True); [d.look(f"/tmp/hang-{i}-{d.host}.png") for d in (A, B)]
            for d in (A, B): d.home()
            if len(hung) > 5: break
        if i % 20 == 19: print(f"      {i + 1}: {len(hung)} hung", flush=True)
    took.sort(); ok(13, f"{N} unlocks by the other device, none hangs", not hung and len(took) == N, hung); print(f"      from the scan on: median {took[len(took) // 2]:.1f} s, longest {took[-1]:.1f} s")
play([make, key, many], stay=[make]); shutil.rmtree(W, True); end()

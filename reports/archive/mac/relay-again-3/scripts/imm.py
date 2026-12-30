"""imm.py FILE: Bonjour types kept as immediates in arm64 code (a Swift text of 15 bytes or less): counts the movz/movk runs that build the 16-bit pieces of each type, in one register or two."""
import re, subprocess, sys
def halves(s):
    b = s.encode().ljust(16, b"\0"); return [int.from_bytes(b[i:i+2], "little") for i in range(0, 16, 2)]
W = {"_vulti._tcp": halves("_vulti._tcp"), "_vbharness._tcp": halves("_vbharness._tcp")}
out = {k: 0 for k in W}; regs = {}
p = subprocess.Popen(["otool", "-tV", sys.argv[1]], stdout=subprocess.PIPE, text=True)
for l in p.stdout:
    m = re.search(r"\tmov[zk]?\t([xw]\d+), #(-?0x[0-9a-f]+|-?\d+)(?:, lsl #(\d+))?", l)
    if not m: continue
    r = m[1][1:]; v = int(m[2], 0); sh = int(m[3] or 0)
    if "\tmovk\t" in l: x = (regs.get(r, 0) & ~(0xffff << sh)) | (v << sh)
    else: x = (v << sh) & (1 << 64) - 1
    regs[r] = x
    for k, h in W.items():
        if x == int.from_bytes(k.encode()[:8], "little"): out[k] += 1
print(sys.argv[1].split("/")[-1], out)

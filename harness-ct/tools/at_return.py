"""What a call leaves at the very instruction it returns to: the registers and
the dead stack (after harness-passkey/notes/at_return.py). `residue` looks a
little later, after some of the harness's own code, and at no register.
    vct needles <operation> >FILE
    NEEDLES=FILE FN=<export, or any symbol> OP=<operation> [SIDE=rust] gdb -batch -x at_return.py vct
Prints counts, never a value: places of 8 bytes or more on the stack, the
longest, how many different bytes in all, and the same for the registers. The
stack is filled with a pattern first, so nothing older is counted."""
import gdb, os, struct
blob, at, forms = open(os.environ["NEEDLES"], "rb").read(), 0, []
def part():
    global at
    n = struct.unpack_from("<I", blob, at)[0]; at += 4 + n
    return blob[at - n:at]
while at < len(blob): forms.append((part().decode(), part()))
run = lambda c: gdb.execute(c, to_string=True)
reg = lambda r: int(gdb.parse_and_eval("$" + r)) & (1 << 64) - 1
AREA = 64 * 1024
run("set pagination off"); run("set confirm off"); run("break main"); run("run plain " + os.environ.get("SIDE", "blood") + " " + os.environ["OP"])
me = gdb.selected_inferior()
run("break *%d" % int(gdb.parse_and_eval("(long)&'" + os.environ["FN"] + "'"))); run("continue")
sp = reg("rsp"); ret = struct.unpack("<Q", bytes(me.read_memory(sp, 8)))[0]
me.write_memory(sp - AREA, b"\xa5" * AREA)
run("delete"); run("tbreak *%d" % ret); run("continue")
assert reg("rip") == ret and reg("rsp") == sp + 8
stack = bytes(me.read_memory(sp - AREA, AREA))
regs = [struct.pack("<Q", reg(r)) for r in "rax rbx rcx rdx rsi rdi rbp r8 r9 r10 r11 r12 r13 r14 r15".split()]
for i in range(16):
    v = gdb.parse_and_eval("$ymm%d" % i)["v4_int64"]
    regs.append(struct.pack("<4Q", *[int(v[j]) & (1 << 64) - 1 for j in range(4)]))
# glibc's memcpy uses these where the processor has AVX-512, whatever the build.
try:
    wide = []
    for i in range(32):
        v = gdb.parse_and_eval("$zmm%d" % i)["v8_int64"]
        wide.append(struct.pack("<8Q", *[int(v[j]) & (1 << 64) - 1 for j in range(8)]))
    regs[-16:] = wide
    print("FOUND | (zmm0 to zmm31 looked at) | |")
except gdb.error: pass
def find(hays, needle):
    places, longest, seen = 0, 0, set()
    for hay in hays:
        i = 0
        while i + 8 <= len(hay):
            o = needle.find(hay[i:i + 8])
            if o < 0: i += 1; continue
            n = 8
            while i + n < len(hay) and o + n < len(needle) and hay[i + n] == needle[o + n]: n += 1
            places += 1; longest = max(longest, n); seen |= set(range(o, o + n)); i += n
    return f"{places} / {longest} / {len(seen)}"
for name, v in forms: print(f"FOUND | {name} | {find([stack], v)} | {find(regs, v)} |")
run("kill")

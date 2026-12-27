# tables.py ZXING_SOURCES SETS.txt > blood/pkg_zxing/tables.blood
# The tables, out of ZXing's own source files and Java's character sets.
import re, sys
src, sets = sys.argv[1], [l.split() for l in open(sys.argv[2])]
rd = lambda p: re.sub(r"//.*", "", re.sub(r"/\*.*?\*/", "", open(f"{src}/com/google/zxing/{p}").read(), flags=re.S))
def out(name, doc, ty, v, per=20, f=str):
    print(f"\n/// {doc}\npub const {name}: [{ty}; {len(v)}] = [")
    for i in range(0, len(v), per): print("    " + ", ".join(f(x) for x in v[i:i + per]) + ",")
    print("]")
print("// Made by checks/packages/zxing/gen/tables.py from ZXing 3.5.3's sources and\n// Java's character sets. Not to be edited.\nnamespace zxing.tables")
v = rd("qrcode/decoder/Version.java"); w = v[v.index("buildVersions() {"):]
blocks, centres = [], []
for m in re.finditer(r"new Version\((\d+),\s*new int\[\]\{([^}]*)\},(.*?)\)\)(?=,\s*new Version|\s*\})", w, re.S):
    c = [int(x) for x in m[2].split(",") if x.strip()]; centres += c + [0] * (7 - len(c))
    e = re.findall(r"new ECBlocks\((\d+),((?:\s*new ECB\(\d+, \d+\),?)+)", m[3] + "))"); assert len(e) == 4, m[1]
    for ec, bs in e:
        b = [int(x) for p in re.findall(r"ECB\((\d+), (\d+)\)", bs) for x in p]; assert len(b) in (2, 4); blocks += [int(ec)] + b + [0] * (4 - len(b))
assert len(centres) == 280 and len(blocks) == 800
out("CENTRES", "Where the small squares of a QR code of version n lie: seven a version, 0 for none.", "u8", centres, 28)
out("BLOCKS", "For each version, for each level L, M, Q, H: check bytes a block; how many blocks of how many data bytes, twice.", "u8", blocks, 20)
info = v[v.index("VERSION_DECODE_INFO = {"):]; info = re.findall(r"0x[0-9A-F]+", info[:info.index("}")]); assert len(info) == 34
out("VERSIONS", "The eighteen bits that name versions 7 to 40.", "u32", info, 10)
f = rd("qrcode/decoder/FormatInformation.java"); f = re.findall(r"\{(0x[0-9A-F]+), (0x[0-9A-F]+)\}", f); assert [int(b, 16) for _, b in f] == list(range(32))
out("FORMATS", "The fifteen bits that name level and mask, by number.", "u32", [a for a, _ in f], 8)
p = rd("pdf417/PDF417Common.java"); num = lambda n: [int(x, 0) for x in re.findall(r"0x[0-9a-fA-F]+|\d+", p[p.index(n + " = {") + len(n) + 4:p.index("}", p.index(n + " = {"))])]
sym, cw = num("SYMBOL_TABLE"), num("CODEWORD_TABLE"); assert len(sym) == len(cw) == 2787 and sym == sorted(sym)
out("SYMBOLS", "Every PDF417 symbol: seventeen modules, in order.", "u32", sym, 12)
out("CODEWORDS", "What each stands for, plus one, plus 929 for the second cluster and twice that for the third.", "u16", cw, 16)
one = {l[0]: list(map(int, l[2:]))[128:] for l in sets if l[0] != "SJIS2" and l[1] != "NO"}
names = [n for n in one if n not in ("ISO8859_1", "UnicodeBigUnmarked", "UTF8", "ASCII", "Big5", "GB18030", "EUC_KR", "GB2312")]
out("HIGH", "The upper 128 of " + ", ".join(names) + ".", "u16", [x for n in names for x in one[n]], 16)
print("".join(f"\npub const {n.upper()}: u64 = {i}" for i, n in enumerate(names)))
two = {int(l[1]): list(map(int, l[2:])) for l in sets if l[0] == "SJIS2"}
rows = [r for r in two if any(x != 0xFFFD for x in two[r])]; assert rows == [*range(0x81, 0x85), *range(0x88, 0xA0), *range(0xE0, 0xEB)]
out("KANJI", "Shift JIS in two bytes: rows 81 to 84, 88 to 9F, E0 to EA, each from 40 to FC.", "u16", [x for r in rows for x in two[r]], 16)

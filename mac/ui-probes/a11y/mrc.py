#!/usr/bin/env python3
"""mrc.py <file.m>: the same file for a runtime without ARC and without synthesized storage.
Properties get an instance variable and @synthesize; strong, copy and weak become plain. No
statement is touched but three that the older runtime cannot take."""
import re, sys
src = open(sys.argv[1]).read()
src = re.sub(r'#if !__has_feature\(objc_arc\)\n.*?#endif\n', '', src, count=1, flags=re.S)
# GCC's runtime reads another version of the protocol record; the question can be put this way too.
src = src.replace('conformsToProtocol:@protocol(NSTextInputClient)', 'respondsToSelector:@selector(selectedRange)')
# There, equal selectors need not be one pointer.
src = re.sub(r'selector == (@selector\([\w:]+\))', r'sel_isEqual(selector, \1)', src)
props = {}
def iface(m):
    name, body = m.group(2), m.group(3)
    found = re.findall(r'@property \(([^)]*)\)\s*(.*?)(\w+);', body)
    props[name] = [n for _, _, n in found]
    ivars = ''.join('    %s_%s;\n' % (t, n) for _, t, n in found)
    body = re.sub(r'@property \(([^)]*)\)', lambda p: '@property (%s)' % re.sub(r'strong|copy|weak|assign', lambda a: 'retain' if a.group(0) in ('strong', 'copy') else 'assign', p.group(1)), body)
    return m.group(1) + ' {\n' + ivars + '}\n' + body + '@end\n'
src = re.sub(r'(@interface (\w+) : \w+)\n(.*?)@end\n', iface, src, flags=re.S)
if len(sys.argv) > 2:  # only the functions named, from a file of tests
    out = ''
    for fn in sys.argv[2:]:
        m = re.search(r'^typedef struct %s .*\n' % fn, src, flags=re.M) or re.search(r'^static [^\n;]*\b%s\(.*?^}\n' % fn, src, flags=re.S | re.M)
        out += m.group(0) + '\n'
    print(out); sys.exit()
for name, ps in props.items():
    if ps: src = src.replace('@implementation %s\n' % name, '@implementation %s\n%s\n' % (name, ''.join('@synthesize %s = _%s;\n' % (p, p) for p in ps)), 1)
print(src)

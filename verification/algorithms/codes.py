"""Independent TOTP reference for fresh single-device and split/join actions."""
import base64
import hmac
import sys
from pathlib import Path

lines = ['namespace kat', 'fn code_case(i: u64) -> bool { match i {']
i = 0
for algo, size in [('Sha1',20), ('Sha256',32), ('Sha512',64)]:
    key = (b'1234567890' * 7)[:size]
    secret = base64.b32encode(key).decode().rstrip('=')
    for digits in (6,7,8):
        for period in (0, 1, 30, 60):
            step = period or 30
            for now in (0,1,29,30,59,60,1111111109,1111111111,1234567890,2000000000,20000000000,2**64-1):
                mac = hmac.digest(key, (now//step).to_bytes(8,'big'), algo.lower())
                pos = mac[-1] & 15
                value = int.from_bytes(mac[pos:pos+4],'big') & 0x7fffffff
                expected = str(value % (10**digits)).zfill(digits)
                remaining = step - now % step
                lines.append(f'    {i} => code_matches("{secret}", .{algo}, {digits}, {period}, {now}u64, "{expected}", {remaining}),')
                i += 1
lines.append('    _ => false,\n} }')
Path(sys.argv[1]).write_text('\n'.join(lines)+'\n')
print(f'TOTP cases: {i} settings and times, each with 9 ordered participant pairs')

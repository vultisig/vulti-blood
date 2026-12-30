"""Rebuild reference outputs and require the recorded digests as well as native parity."""
from pathlib import Path
import os
import re
import subprocess
import sys

here = Path(__file__).resolve().parent
root = Path(os.environ.get('VULTI_ROOT', here.parents[1])).resolve()
os.environ['VULTI_ROOT'] = str(root)
cic = here.parent / 'cic'
runs = [(here/'mlkem.py', here/'mlkem.log')]
for name in ('gf256', 'truncation', 'chacha_port', 'rounding'):
    log = 'compare.log' if name == 'rounding' else name+'.compare'
    runs.append((cic/name/'compare.py', cic/name/log))


def evidence(text):
    return [s for s in text.splitlines() if re.search(r'[0-9a-f]{64}', s)
            or s.startswith(('ok listed=', 'Matched ', 'Agreement on ', 'Both output limbs'))]


for script, receipt in runs:
    expected = evidence(receipt.read_text())
    if not any(re.search(r'[0-9a-f]{64}', s) for s in expected) or not any(
            'executed=1 passed=1 failed=0 skipped=0 refused=0' in s for s in expected):
        sys.exit('Incomplete reference receipt '+str(receipt))
    result = subprocess.run([sys.executable, '-B', script, root], stdout=subprocess.PIPE, text=True)
    print(result.stdout, end='', flush=True)
    result.check_returncode()
    if evidence(result.stdout) != expected:
        sys.exit('Reference output or coverage changed for '+str(script))

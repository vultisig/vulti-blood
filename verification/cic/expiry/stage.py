"""Stage the two fields the scan expiry predicate reads."""
from pathlib import Path
from shutil import copyfile
import sys

root, work = map(Path, sys.argv[1:])
here = Path(__file__).resolve().parent
source = root / 'blood/ui_app/core/scan_asks.blood'
lines = source.read_text().splitlines()

def one(prefix):
    line, = [s for s in lines if s.startswith(prefix)]
    return line

if ' at: u64,' not in one('struct Mine {') or 'mine: Option<Mine>' not in one('    mine: '):
    raise ValueError('scan state fields changed')
predicate = one('pub fn Model.looks_on(')
if not predicate.endswith('}'):
    raise ValueError('expected a complete one-line method')

pkg = work / 'apps/vproof'
(pkg / 'specs').mkdir(parents=True)
(pkg / 'proofs').mkdir()
copyfile(here / 'package.blood', pkg / 'package.blood')
copyfile(here / 'expiry_spec.blood', pkg / 'specs/Model_looks_on_spec.blood')
copyfile(here / 'expiry.proof', pkg / 'proofs/expiry.proof')
(pkg / 'body.blood').write_text('\n'.join([
    'namespace vproof', one('pub const LIFE:'),
    'struct Mine { at: u64 }', 'struct Model { mine: Option<Mine> }', predicate, ''
]))

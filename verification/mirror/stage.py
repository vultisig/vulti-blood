"""Exercise macOS mirror policy on the sync package's namespaced vault."""
from pathlib import Path
import re,sys
root,out=map(Path,sys.argv[1:])
mac=root/'mac/blood-ffi'
def extract(module, *prefixes):
    lines=(mac/(module+'.blood')).read_text().splitlines()
    for tag in prefixes:
        i,=[n for n,line in enumerate(lines) if line.startswith(tag)]
        j=i
        if 'fn ' in tag and not lines[i].endswith('}'):
            j=lines.index('}',i)
        yield '\n'.join(lines[i:j+1])
body=['namespace mirror',
      *extract('sharing','pub const SHARED_ENTRY_ID:', 'pub const SHARE_STATUS_PREFIX:', 'pub fn status_device('),
      *extract('wire','pub fn wipe(', 'pub fn wipe_all(', 'fn is_owner_marker('),
      *extract('reconcile','const DECOY_ENTRY_ID:', 'const DEVICE_ENTRY_PREFIX:', 'fn number_after(', 'fn device_of(', 'fn over('),
      '@overflow(wrap)', *extract('reconcile','fn plus(', 'fn copied(', 'fn mirrored(', 'fn plan(', 'fn copy_of(')]
code='\n\n'.join(body).replace('mac.wire.', '').replace('mac.sharing.', '').replace('key_shares.Vc','vault.shares.Vc')
(out/'mac.blood').write_text(re.sub(r'\bvault\.', 'sync.vault.', code)+'\n')

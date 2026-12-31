"""The app's core alone, without a screen or the toolkit: make.py <repo> <package folder>"""
import re,sys
from pathlib import Path
repo,to=map(Path,sys.argv[1:3]); ui=repo/'blood/ui_app'; (to/'core').mkdir(parents=True,exist_ok=True)
for n in "keys renew backup stored keychange session call device places beside blobs lockbox orbit_selection alone_key build_kind given_back".split():
    if n in ("alone_key", "build_kind", "given_back") and not (ui/f'core/{n}.blood').exists(): continue   # the core from before it
    (to/'core'/f'{n}.blood').write_text((ui/f'core/{n}.blood').read_text())
t=(ui/'core/link.blood').read_text()
for l in ('Real','Either'):
    t,k=re.subn(rf'(?ms)(?:^///[^\n]*\n)*^pub layer {l}\(.*?^}}\n','',t); assert k==1,l
(to/'core/link.blood').write_text(t)
import subprocess
stubs=dict(
 accounts='''namespace app.accounts
pub enum Ask { Me, Name { account: u32 }, Read { path: str, most: u64 }, Owner { path: str, most: u64 }, Names { path: str }, Write { path: str, bytes: Vec<u8> }, Remove { path: str }, RemoveFolder { path: str } }
pub enum Told { Nothing, Done, Account { id: u32 }, Name { name: str }, File { owner: u32, bytes: Vec<u8> }, Names { all: Vec<str> } }
''',
 addresses='''namespace app.addresses
pub fn take_locked(mut _s: app.stored.Stored) needs { app.device.Disk } { }
''',
 relay='''namespace app.relay
pub const FILE: str = "main/relay.json"
pub const TOLD: str = "main/news-uses.json"
pub const OWN_USES: str = "main/uses.bin"
pub const NAME: str = "main/device-name"
''',
 boxes='namespace app.boxes\npub const FILE: str = "main/activity-peers.json"\n',
 inbox='namespace app.inbox\npub const FOLDER: str = "main/inbox"\npub const DONE: str = "main/done.json"\npub const PEERS: str = "main/peers.json"\n',
 fill='namespace app.fill\nconst CODES_OUT: str = "main/codes-out.json"\n',
 quick='namespace app.quick\npub fn erase() needs { app.device.Disk } { }\n',
 pair='namespace app.pair\npub fn same(a: [u8], b: [u8]) -> bool { a.len() >= 65 && b.len() >= 65 && std.bytes.eq(a[0..65], b[0..65]) }\n',
 browser='namespace app.browser\npub fn logins_on(_site: str, _user: Option<str>, _all: [vault.entry.Entry]) -> Vec<u64> { [] }\n',
 auto='''namespace app.auto
pub fn mark_of(b: [u8]) -> str { std.enc.hex_str(b) }
''',
 times='''namespace ui_shell.times
pub service Times {
    fn set(path: str, ns: i64) -> bool
    fn package(_path: str) -> Option<bool> { .None }
}
''')
for n,t in stubs.items(): (to/'core'/f'stub_{n}.blood').write_text(t)

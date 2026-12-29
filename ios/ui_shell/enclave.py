"""Select the physical phone's Apple providers when assembling the iOS workspace."""
from pathlib import Path
import sys
root = Path(sys.argv[1])
entry = root / 'app/main.blood'
s = entry.read_text()
s = s[:s.index('/// STAND-IN: the folder')] + s[s.index('/// Like the desktop bundle'):]
def sub(old,new):
    global s
    if s.count(old) != 1:
        raise ValueError(old)
    s = s.replace(old,new)
sub('let .Some(k) = move soft(folder) else { return 0 }','let k = app.device_keys.All.new()')
s = s.replace('app.device.Soft','app.device_keys.All')
sub('s.key.wipe()', 's.wipe()')
sub('    version: str\n    keys:', '    version: str\n    drawn: std.sync.Shared<std.sync.Mutex<u64>>\n    keys:')
sub('keys: move keys\n','keys: move keys\n        drawn: std.sync.Shared.new_mutex<u64>(0)\n')
sub('version: _, keys,','version: _, drawn, keys,')
sub('std.sync.Shared.with_mutex<app.device_keys.All, ()>', 'std.sync.Shared.release_mutex<u64>(move drawn)\n    std.sync.Shared.with_mutex<app.device_keys.All, ()>')
sub('    provide { key_shares.System, app.device.Folder(folder)', '''    let mine = std.sync.Shared.new_mutex<u64>(0)
    defer std.sync.Shared.release_mutex<u64>(move mine)
    provide { key_shares.System, app.device.Folder(folder)''')
# Worker threads inherit only shareable selectors. Each has a separate
# authorization slot. Never pass std.Unsafe or an LAContext into spawn.
services = 'ui_shell.times.Sys, objc.Runtime, objc.BlockSys, ui_shell.cf.Sys, ui_shell.wait.Dispatch, ui_shell.auth.La, ui_shell.auth.Ends, ui_shell.keychain.Sec, ui_keys.Swift'
layers = 'objc.DarwinBlockRuntime, ui_shell.keychain.Items.Live, ui_keys.Keys.Live, PhoneTouch, '
for state, auth in [('keys','mine'),('k.keys','k.drawn')]:
    providers = layers if state == 'keys' else (
        'objc.Runtime, objc.BlockSys, objc.DarwinBlockRuntime, ui_shell.cf.Sys, ui_shell.wait.Dispatch, '
        'ui_shell.auth.La, ui_shell.auth.Ends, ui_shell.keychain.Sec, ui_shell.keychain.Items.Live, '
        'ui_keys.Swift, ui_keys.Keys.Live, PhoneTouch, ')
    sub('app.device.Guarded('+state+')', providers+
        'app.device_keys.Real('+state+', '+auth+', phone_store(), phone_store())')
for fn in ['hand','opened']:
    i=s.index('needs { ',s.index('fn '+fn+'('))+8
    s=s[:i]+services+', '+s[i:]
for fn in ['event','closed','event_drawing']:
    i=s.index('needs { ',s.index('fn '+fn+'('))+8
    s=s[:i]+'std.Unsafe, '+s[i:]
sub('let h = opened(begun, previous, wake)', 'let h = provide { ui_shell.times.Sys, ui_shell.auth.La, ui_shell.auth.Ends, ui_shell.keychain.Sec, ui_keys.Swift } { opened(begun, previous, wake) }')
sub('provide { ui.WindowHost, std.sys.Host','provide { std.Unsafe, ui.WindowHost, std.sys.Host')
sub('let o = way_out("iPhone", if k.bell is .Some(b) { b.raw() } else { -1 }, "")', """provide { ui_shell.keychain.Sec, ui_shell.keychain.Items.Live } { k.identity = app.net_identity.read(phone_store()) }
                        let o = way_out("iPhone", if k.bell is .Some(b) { b.raw() } else { -1 }, k.identity.text)""")
sub('provide { app.net_identity.Paper(folder.clone()) }', 'provide { ui_shell.keychain.Items.Live }')
sub('app.net_identity.test_store()', 'phone_store()')
# The native host resolves the entitled app group before opening any vault.
sub('let scripted = line.len() == 6 && line[5] == "script"', '''let scripted = false
    if line.len() != 6 || !line[5].starts_with("/") { return 0 }
    let group = app.places.select_home(line[0], line[5]) ?? return 0''')
sub('(!scripted && line.len() != 4 && line.len() != 5) || ', '')
sub('struct Hand { folder:', 'struct Hand { group: app.places.Home, folder:')
sub('let Hand { folder,', 'let Hand { group, folder,')
sub('Hand { folder: folder.clone()', 'Hand { group: group.clone(), folder: folder.clone()')
sub('struct Kept {','struct Kept {\n    group: app.places.Home')
sub('shared<Kept>(Kept {','shared<Kept>(Kept {\n        group: group.clone()')
sub('let Kept { way,', 'let Kept { group: _, way,')
sub('app.device.Folder(folder), objc.DarwinBlockRuntime', 'ui_shell.times.Sys, ui_shell.times.Times.Live, app.places.Selected(group), objc.DarwinBlockRuntime')
sub('app.device.Folder(folder.clone()) } { s.load()', 'ui_shell.times.Sys, ui_shell.times.Times.Live, app.places.Selected(group) } { s.load()')
sub('app.device.Folder(folder.clone()), objc.Runtime', 'ui_shell.times.Sys, ui_shell.times.Times.Live, app.places.Selected(k.group.clone()), objc.Runtime')
sub('    group: app.places.Home\n', '    group: app.places.Home\n    launch: Vec<u8>\n')
sub('        group: group.clone()\n', '        group: group.clone()\n        launch: begun.to_vec()\n')
sub('let Kept { group: _, way,', 'let Kept { group: _, launch: _, way,')
sub('app.places.Selected(group) } { s.load() }', '''app.places.Selected(group.clone()) } { s.load() }
    s.route.enabled = true
    s.route.other = group.has_other()''')
sub('if kind == ui.engine.EV_TICK { phone_display(h, false) }', '''if kind == ui.engine.EV_TICK {
            phone_display(h, false)
            if switch_phone(h) { return flags | ui.ios.REQ_WANTS_FRAME }
        }''')
(entry.parent / 'vault_route.blood').write_text(Path(__file__).with_name('vault_route.blood').read_text())
s=s.replace('phone_store(), phone_store()', 'phone_store(), phone_shared()')
s+='''
@export("vulti_ios_storage_ready")
pub fn storage_ready(own: [u8], shared: [u8]) -> bool {
    provide { std.sys.SystemFs } {
        let a = std.text.from_utf8_slice(own) ?? return false
        let g = std.text.from_utf8_slice(shared) ?? return false
        !a.is_empty() && app.places.select_home(a, g).is_some()
    }
}

fn phone_shared() -> ui_shell.keychain.Store {
    ui_shell.keychain.Store { service: "org.vulti.blood.shared", group: "243DQ8379V.org.vulti.blood.shared" }
}
'''

for f in [*entry.parent.glob('*_tests.blood'),entry.parent/'phone_walk.blood']:
    f.unlink()
entry.write_text(s+'''
fn phone_store() -> ui_shell.keychain.Store {
    ui_shell.keychain.Store { service: "org.vulti.blood.enclave" }
}

layer PhoneTouch: app.device_keys.Check needs { ui_shell.auth.La, ui_shell.auth.Ends, ui_shell.cf.Sys, ui_shell.wait.Dispatch, objc.BlockRuntime } {
    fn ask(reason: str) -> u64 {
        let .Some(g) = move ui_shell.auth.ask(reason) else { return 0 }
        g.pass().number()
    }
    fn context(check: u64) -> Option<ui_shell.cf.Ref> { ui_shell.auth.number_context(check) }
    fn end(check: u64) { ui_shell.auth.end_number(check) }
}
''')

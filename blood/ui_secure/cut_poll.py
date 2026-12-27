#!/usr/bin/env python3
"""cut_poll.py <shell_mac.m>: the Mac shell's event pump as it stands there, for keys.m."""
import re, sys
s = open(sys.argv[1]).read()
def one(pattern, must=True):
    m = re.search(pattern, s, flags=re.S | re.M)
    if not m and must: sys.exit('cut_poll.py: not found: ' + pattern)
    return m.group(0) + '\n' if m else ''
def fn(name, must=True): return one(r'^(?:static )?[^\n;(#]*\b%s\([^;{]*\{\n.*?^\}\n' % name, must)
out = fn('event_moves_focus', False)
for f in ('shell_takes_secret', 'inbox_push_core_locked', 'inbox_push_locked', 'inbox_free_locked', 'inbox_tail_is_preedit_clear_locked',
          'inbox_drop_stale_preedit_locked', 'inbox_push_secret', 'inbox_push', 'blood_ui_set_ime_cursor'): out += fn(f)
# Not there before the mend.
for f in ('count_key_hold', 'match_key_hold', 'match_key_due', 'pump_mask'): out += fn(f, False)
out += fn('blood_ui_poll_impl').replace('@autoreleasepool {', '{').replace('__strong ', '')
# The keys of a secret field, from the header beside it.
s = open(sys.argv[1].replace('shell_mac.m', 'secret_mac.h')).read()
keys = one(r'^enum \{ MAC_KEY_UNITS[^\n]*$') + one(r'^static UInt32 g_secure_dead[^\n]*$') + one(r'^static UniChar g_secure_half[^\n]*$', False) + one(r'^static void mac_secure_dead_reset[^\n]*$') + one(r'^#define MAC_IS_FUNCTION_KEY[^\n]*$', False) + one(r'^enum \{ MAC_STACK_WIPE[^\n]*$', False)
for f in ('mac_secure_translate', 'mac_same_units', 'mac_secure_key_has_text', 'mac_secure_text_key', 'mac_units_utf8', 'mac_secure_key_utf8', 'mac_secure_own_text'): keys += fn(f)
keys += '__attribute__((noinline)) ' + fn('mac_secure_wipe_stack', False) if 'mac_secure_wipe_stack' in s else ''
print(keys + out)

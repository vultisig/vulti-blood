#!/usr/bin/env python3
"""cut.py <shell_mac.m>: the input method's part of the Mac shell, as it stands there: the functions
its NSTextInputClient methods call, the methods, and what sets the cursor. Fails if one is gone."""
import re, sys
s = open(sys.argv[1]).read()
def one(pattern):
    m = re.search(pattern, s, flags=re.S | re.M)
    if not m: sys.exit('cut.py: not found: ' + pattern)
    return m.group(0) + '\n'
def fn(name): return one(r'^(?:static )?[^\n;(#]*\b%s\([^;{]*\{\n.*?^\}\n' % name)
# `more`: beside what blood/ui_secure/cut_poll.py has cut already.
more = sys.argv[2:] == ['more']
print('#ifdef CUT_FUNCTIONS')
if not more:
  if 'event_moves_focus(' in s: print(fn('event_moves_focus'))  # since the hold begins at the inbox
  for f in ('shell_takes_secret', 'inbox_push_core_locked', 'inbox_push_locked', 'inbox_free_locked', 'inbox_tail_is_preedit_clear_locked',
          'inbox_drop_stale_preedit_locked', 'inbox_push_secret', 'first_scalar', 'blood_ui_set_ime_cursor'):
    print(fn(f))
for f in ('nsstring_to_utf8', 'utf8_scalar_step', 'utf8_byte_offset_to_utf16', 'utf16_offset_to_utf8'): print(fn(f))
print(one(r'^typedef struct ImePreeditSnap \{.*?^\} ImePreeditSnap;\n'))
for f in ('snapshot_ime_preedit', 'ime_push_replacement_locked', 'plain_string_from_ime', 'blood_ui_ime_preedit', 'blood_ui_ime_commit'): print(fn(f))
print('#else')
print(one(r'^// --- NSTextInputClient .*?(?=^// --- Standard Edit menu)'))
print('#endif')

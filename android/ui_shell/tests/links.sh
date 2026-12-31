#!/bin/sh
# links.sh      which links of other apps and pages the app is offered for, as the released app is: a site's link for setting up codes (`otpauth:`) and a
# code of Vulti's. Each by an ordinary filter: no order of ours before other apps, and nothing for Android to verify (apk.sh adds that where it may).
set -eu
here=$(cd "$(dirname "$0")" && pwd)
python3 -I - "$here/../AndroidManifest.xml" <<'PYTHON'
import sys, xml.etree.ElementTree as ET
A = '{http://schemas.android.com/apk/res/android}'
found = {}
for a in ET.parse(sys.argv[1]).getroot().iter('activity'):
    for f in a.iter('intent-filter'):
        names = {x.get(A + 'name') for x in f}
        for d in f.iter('data'):
            s = d.get(A + 'scheme')
            if s in (None, 'content'): continue
            assert s not in found, s + ' twice'
            assert {'android.intent.action.VIEW', 'android.intent.category.DEFAULT', 'android.intent.category.BROWSABLE'} <= names, names
            assert f.get(A + 'priority') is None and f.get(A + 'autoVerify') is None and f.get(A + 'order') is None
            found[s] = (a.get(A + 'name'), d.get(A + 'host'), d.get(A + 'path'))
assert found == {'https': ('.Main', 'vulti.org', '/c'), 'otpauth': ('.Main', None, None)}, found
print("Links: codes' setup and Vulti's own, one ordinary filter each")
PYTHON

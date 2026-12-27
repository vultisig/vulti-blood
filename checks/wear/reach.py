#!/usr/bin/env python3
"""reach.py APK DEXDUMP: the calls of UniFFI's Kotlin that are left in a watch app shrunk without `-keep class uniffi.vulti_ffi.** { *; }`
(checks/wear/reach.sh): what R8 found the app can reach. One name a line, as wear/calls.txt has them."""
import re, subprocess, sys
text = subprocess.run([sys.argv[2], "-d", sys.argv[1]], capture_output=True, text=True, errors="replace").stdout
print("\n".join(sorted(set(re.findall(r"invoke-\w+(?:/range)? \{[^}]*\}, \S+?\.uniffi_vulti_ffi_fn_((?:func|method|constructor)_\w+):", text)))))

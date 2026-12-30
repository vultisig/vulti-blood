"""Session.seal refuses an exhausted counter before it calls the AEAD.

A reading of the source, not a run: what seal gives back at the last counter is the same either
way (Malformed, no ciphertext, the counter as it was), so no test of its behaviour can tell the
two orders apart. The source from before the mend (cd545c3b^) fails this."""
import sys
from pathlib import Path
source = (Path(sys.argv[1]) / "blood/pairing/pairing.blood").read_text()
start = source.index("pub fn Session.seal(")
function = source[start:source.index("\n}", start) + 2]
guard = function.find("if s.send.counter == LAST { fail .Malformed }")
aead = function.find("std.crypto.")
if guard < 0 or aead < 0:
    sys.exit("Session.seal: no exhaustion guard or no AEAD call found")
if guard > aead:
    sys.exit("Session.seal calls the AEAD before it refuses an exhausted counter")
print("Session.seal refuses an exhausted counter before the AEAD call")

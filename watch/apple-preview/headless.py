"""Exclude desktop host objects from the standalone watch archive."""
from pathlib import Path
import re

# Run only on the toolkit copy in the isolated preview workspace. Keep the
# Blood modules and symbol allowlist. The watch host supplies its own canvas.
p = Path("pkg/ui/package.blood")
s = p.read_text()
for platform in ("linux", "macos", "windows"):
    s, n = re.subn(rf"^        {platform}: Link \{{\n.*?^        \}}\n", "", s,
                   flags=re.MULTILINE | re.DOTALL)
    if n != 1:
        raise SystemExit(f"expected one desktop link block for {platform}")
if "c_sources:" in s or "ld_flags:" in s or "frameworks:" in s:
    raise SystemExit("unexpected native host in staged toolkit")
p.write_text(s)

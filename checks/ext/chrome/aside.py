"""A program cannot stand among tests nor use what is written in them: in this copy of the workspace they have other names (as blood/ui_app/helpers-check.py)."""
import sys
from pathlib import Path
ws = Path(sys.argv[1])
for folder, files in [("app", "tests/*.blood"), ("shell/ui_shell", "peer_tests.blood")]:
    to = ws / folder / "made_up"; to.mkdir()
    for n, f in enumerate(sorted((ws / folder).glob(files))): f.rename(to / f"part{n}.blood")

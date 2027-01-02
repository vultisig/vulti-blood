#!/usr/bin/env python3
"""version-said.py APP    in APP, the build's own copy of the released watch app: its screen says the version as every Blood app does, without the whole number that the
system counts by (decision 103). Its look, gold, and its icon are the released app's as they are."""
import sys
from pathlib import Path
screen = Path(sys.argv[1]) / "android/watch/src/main/java/com/vulti/watch/WatchActivity.kt"; s = screen.read_text()
a, b = '"${BuildConfig.VERSION_NAME} (${BuildConfig.VERSION_CODE % 1_000_000_000})"', "BuildConfig.VERSION_NAME"
if s.count(a) != 1: sys.exit("version-said: the version is not said where it was")
screen.write_text(s.replace(a, b))

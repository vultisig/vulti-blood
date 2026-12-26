#!/bin/sh
# Runs a command in a network namespace of its own, whose only interface is
# loopback: nothing it does can leave this machine. Needs root.
set -eu
exec unshare -n -- python3 -I -c '
import fcntl, os, socket, struct, sys
s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
fcntl.ioctl(s, 0x8914, struct.pack("16sH14x", b"lo", 0x1 | 0x40))  # SIOCSIFFLAGS: UP|RUNNING
s.close()
os.execvp(sys.argv[1], sys.argv[1:])
' "$@"

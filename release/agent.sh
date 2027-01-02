#!/bin/sh
# release/agent.sh ARCH OUT      vulti-agent for an AI agent's own server, as the released one ships it: vulti-agent-linux-ARCH.tar.gz with one folder, vulti-agent/, and the
# program at bin/vulti-agent (blood/ui_app/screens/d_setup.blood tells people that path). ARCH x64 or arm64. Called by release/build.sh.
# One file and the licences: no Java, no library beside it. NOT SHIPPABLE YET (reports/production/agent.md).
set -eu
here=$(cd "$(dirname "$0")" && pwd); vb_root=$(cd "$here/.." && pwd); VB_PACKAGED=yes; export VB_PACKAGED; . "$here/lib.sh"; . "$here/tools.sh"
arch=${1:?x64 or arm64}; mkdir -p "${2:?the folder for the package}"; out=$(cd "$2" && pwd); w=$out/work; rm -rf "$w"; mkdir -p "$w/pack/vulti-agent/bin"
: "${BLOOD_SRC:?a clone of the fork with the toolkit, for its cbor}" "${BLOOD_STD_STORE:?the store of the std}"
unset VB_AGENT_TRIAL
case $arch in
    x64) cc=$(VB_CC_HELD=1 sh "$vb_root/linux/pkg/cc.sh"); vb_start_files "$w" "$VB_PIN_LINUX_START_SHA256" $cc ;;
    # The cross C library is this machine's; its compiler and linker are the pinned ones.
    arm64) cc="$(VB_CC_HELD=1 sh "$vb_root/linux/pkg/cc.sh") --target=aarch64-linux-gnu -fuse-ld=lld" ;;
    *) vb_die "ARCH is $arch: x64 or arm64" ;;
esac
vb_made_by "$w" cc "$VB_PIN_LINUX_CC"; vb_made_by "$w" ld "$VB_PIN_LINUX_LD"
printf '#!/bin/sh\nexec %s "$@"\n' "$here/named-cc $cc" > "$w/cc"; chmod +x "$w/cc"
if [ -n "${BLOOD_CACHE_DIR:-}" ]; then BLOOD_CACHE_DIR=$(realpath -m "$BLOOD_CACHE_DIR")/agent-$arch; export BLOOD_CACHE_DIR; fi
p=$w/vulti-agent
BLOOD_CC=$w/cc VB_NAMES=$w/names VB_AGENT_VERSION=$VB_VERSION sh "$vb_root/harness-agent-net/build.sh" "$p" "$arch" > "$w/build.log" 2>&1 || { tail -20 "$w/build.log" >&2; exit 1; }
n=$w/names/$(sha256sum < "$p" | cut -c1-16).named; [ -f "$n" ] || vb_die "no link with names of $p"; python3 "$vb_root/checks/crash/where.py" "$n" "$p"; mv "$n" "$w/names/vulti-agent.named"; rm -f "$w"/names/????????????????.named
python3 "$vb_root/checks/notices/parts.py" linked agent "$w/names/vulti-agent.named"
# Nothing but the C library, and none newer than the oldest system that it is for (LINUX_AGENT_GLIBC): a server is seldom the newest.
python3 - "$p" <<'P'
import re, subprocess, sys
said = subprocess.run(["readelf", "-dVW", sys.argv[1]], capture_output=True, text=True, check=True).stdout
libs = sorted(set(re.findall(r"Shared library: \[([^\]]+)\]", said))); new = max(tuple(map(int, v.split("."))) for v in re.findall(r"GLIBC_(\d+\.\d+)", said))
print(f"release: vulti-agent loads {' '.join(libs)}; needs glibc {'.'.join(map(str, new))} or newer")
if any(not re.match(r"lib(c|m|dl|pthread)\.so|ld-linux", l) for l in libs) or new > (2, 34): sys.exit("release: it asks for more than a server has")
P
run=; [ "$arch" = "$(uname -m | sed 's/x86_64/x64/; s/aarch64/arm64/')" ] || run="$(command -v qemu-aarch64 || command -v qemu-aarch64-static || vb_die "no qemu-aarch64, to start the arm64 program with (Ubuntu: qemu-user-static)") -L /usr/aarch64-linux-gnu"
[ "$($run "$p" --version)" = "vulti-agent $VB_VERSION" ] || vb_die "it says '$($run "$p" --version)', not vulti-agent $VB_VERSION"
# The arm64 program is asked the same by way of qemu, which hands the environment and the open file on.
if [ -z "$run" ]; then python3 "$here/switches.py" --ends 0 "$p" --version; else printf '#!/bin/sh\nexec %s "%s" "$@"\n' "$run" "$p" > "$w/by-qemu"; chmod +x "$w/by-qemu"; python3 "$here/switches.py" --ends 0 "$w/by-qemu" --version; fi || vb_die "it hears a switch of the runtime"
# It starts: nothing is shared yet, and an agent's client gets the tools (no network, no owner). With an owner: checks/net/members/found.py.
python3 "$here/agent_starts.py" "$w/home" "$VB_VERSION" $run "$p"
install -m 0755 "$p" "$w/pack/vulti-agent/bin/vulti-agent"
install -m 0644 "$vb_root/blood/helpers/agent_net/README.md" "$w/pack/vulti-agent/README.md"
python3 "$vb_root/checks/notices/parts.py" put agent "$w/pack/vulti-agent"
python3 -I - "$w/pack" "$out/vulti-agent-linux-$arch.tar.gz" "$(vb_epoch)" <<'P'
import gzip, os, sys, tarfile
top, to, t = sys.argv[1], sys.argv[2], int(sys.argv[3])
with open(to, "wb") as f, gzip.GzipFile("", "wb", 9, f, t) as z, tarfile.open(fileobj=z, mode="w", format=tarfile.USTAR_FORMAT) as tar:
    for d, ds, fs in os.walk(top):
        ds.sort()
        for n in sorted(ds + fs):
            p = os.path.join(d, n); i = tar.gettarinfo(p, os.path.relpath(p, top)); i.uid = i.gid = 0; i.uname = i.gname = "root"; i.mtime = t
            i.mode = 0o755 if i.isdir() or os.access(p, os.X_OK) else 0o644
            tar.addfile(i, open(p, "rb") if i.isfile() else None)
P

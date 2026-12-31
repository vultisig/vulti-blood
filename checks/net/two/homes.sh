#!/bin/bash
# homes.sh OUT COMMAND ...: runs the command and writes to OUT, at each change, which of the four relays (127.0.0.N) each walking device is connected to (/proc/net/tcp).
# Four relays equally near make the home a matter of chance: two devices whose homes were different and both changed never find each other by iroh. Some runs link, some do not:
#   DELAY=1 sh ../iroh/app/pair.sh IROH_RELAY bash homes.sh OUT bash both.sh TAILCAT_PEER VULTI_UI NEW_FOLDER i 0 1 30
o=$1; shift
python3 -I - "$o" <<'P' &
import os,sys,time,re
o=open(sys.argv[1],"w");last=None
while True:
    ino={}
    for l in open("/proc/net/tcp").read().splitlines()[1:]:
        f=l.split(); ip,p=f[2].split(":")
        if f[3]=="01" and int(p,16)==443 and ip.endswith("00007F"): ino[f[9]]=int(ip[:2],16)
    r={}
    for p in os.listdir("/proc"):
        if not p.isdigit(): continue
        try:
            c=open(f"/proc/{p}/cmdline").read().split("\0")
            if len(c)<4 or c[1]!="walk": continue
            for fd in os.listdir(f"/proc/{p}/fd"):
                m=re.match(r"socket:\[(\d+)\]",os.readlink(f"/proc/{p}/fd/{fd}"))
                if m and m[1] in ino: r.setdefault(os.path.basename(c[3])[:8]+" "+c[2][-4:],set()).add(ino[m[1]])
        except OSError: pass
    s=str({k:sorted(v) for k,v in sorted(r.items())})
    if s!=last: print(round(time.time(),1),s,file=o,flush=True);last=s
    time.sleep(.2)
P
q=$!; "$@"; c=$?; kill $q; exit $c

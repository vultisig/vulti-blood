import glob
# The Kotlin that the Blood package replaces, and the Blood. loc.py <Vulti checked out at AGENT_COMMIT>
import sys, os
W=sys.argv[1]+'/'; R0=os.path.dirname(os.path.abspath(__file__))+'/../../../'
E='android/vault/src/main/java/com/vulti/engine/'; T='desktop/src/main/kotlin/com/vulti/desktop/'
R=[(T+'agent/AgentMain.kt','command line, join with retries',[(1,123)]),
(T+'agent/AgentMcp.kt','the MCP loop',[(44,94)]),
(T+'agent/RemoteAgent.kt','putting it together',[(39,47),(94,168)]),
(E+'Engine.kt','joining',[(373,402),(624,735),(846,952),(3059,3228)]),
(E+'Wire.kt','frames, sockets',[(1,300),(341,441)]),
(E+'BlobPipe.kt','files',[(1,107)]),
(E+'AutoSync.kt','automatic sync as a member',[(217,300),(407,640),(868,987),(3414,3575),(3731,3848)]),
(E+'AutoSync.kt','asks and grants',[(2285,2362),(2713,3012)]),
(E+'Quick.kt','the shared quick store',[(120,129),(376,400),(443,497),(655,770),(798,875)]),
(E+'Store.kt','membership, saves, packages',[(311,366),(1263,1285),(1723,1745),(2231,2235),(2446,2553),(2635,2653),(2694,2742)]),
(E+'Tailcat.kt','addresses kept',[(155,235)]),
(T+'core/DesktopStore.kt','files on disk',[(40,186),(210,300)]),
(T+'core/Fs.kt','writing files',[(1,71)])]
def code(ls):
    n=0; block=False
    for l in ls:
        s=l.strip()
        if block:
            if '*/' in s: block=False
            continue
        if s.startswith('/*'):
            if '*/' not in s: block=True
            continue
        if s and not s.startswith('//') and not s.startswith('import '): n+=1
    return n
a=b=0
for f,w,rs in R:
    ls=open(W+f).read().split('\n'); x=[]
    for p,q in rs: x+=ls[p-1:q]
    a+=len(x); b+=code(x); print(f"{f.split('/')[-1]:18} {w:34} {len(x):5} {code(x):5}  {', '.join(f'{p}-{q}' for p,q in rs)}")
print('kotlin',a,b)
a=b=0
for f in sorted(glob.glob(R0+'blood/helpers/agent_net/*.blood')):
    ls=open(f).read().split('\n'); a+=len(ls)-1; b+=code(ls); print(f.split('/')[-1],len(ls)-1,code(ls))
print('blood',a,b)
for f in ['keys.rs','seam.rs','lib.rs']:
    ls=open(R0+'harness/agent-net/src/'+f).read().split('\n'); print(f,len(ls)-1,code(ls))

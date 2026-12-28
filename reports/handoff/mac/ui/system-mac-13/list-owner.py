# names and dates only, never contents: lstat of each name in the owner's app folder
import os,sys,time
R=os.path.expanduser('~/Library/Application Support/Vulti Blood Screens'); o=[]
for r,ds,fs in os.walk(R):
    for n in ['.']+ds+fs:
        p=os.path.normpath(os.path.join(r,n))
        try: s=os.lstat(p)
        except OSError as e: o.append((0,p,'?')); continue
        o.append((s.st_mtime,s.st_ctime,os.path.relpath(p,R)))
o=sorted(set(o),key=lambda x:x[-1])
with open(sys.argv[1],'w') as f:
    for x in o: f.write(f'{x[0]:.3f}\t{x[1]:.3f}\t{x[2]}\n')
m=max(o); print(time.strftime('%F %T'),len(o),'names; newest change',time.strftime('%F %T',time.localtime(m[0])),'; newest inode change',time.strftime('%F %T',time.localtime(max(x[1] for x in o))))

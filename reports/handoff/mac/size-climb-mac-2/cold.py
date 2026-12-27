# cold.py <rounds>: from the start of the process to its first frame asked for, and memory; the bundles in turn, each with no argument
import os,subprocess,time,sys,statistics as st
E='SCRATCH/mac3/e104'; r={'ship':[],'driver':[]}; ld=[]
for k in range(int(sys.argv[1])):
    for w in (('ship','driver') if k%2 else ('driver','ship')):
        pipe=f'{E}/cold/{w}.pipe'
        if not os.path.exists(pipe): os.mkfifo(pipe)
        log=f'{E}/cold/{w}.run'; f=open(log,'w'); ld.append(os.getloadavg()[0]); t=time.time()
        p=subprocess.Popen([f'{E}/cold/{w}/Vulti Blood Ship.app/Contents/MacOS/vulti-blood'],stderr=f,stdout=f,env={**os.environ,'DYLD_INSERT_LIBRARIES':f'{E}/shipkit2.dylib','PARKIT':pipe,'FIRST':'1','BLOOD_UI_TEST_PASTEBOARD':'org.vulti.blood.ship.test'})
        while time.time()-t<8 and 'first' not in open(log).read(): time.sleep(.01)
        s=[l for l in open(log) if l.startswith('first')]; r[w].append((float(s[0].split()[1])-t)*1000 if s else None)
        p.terminate(); p.wait(); time.sleep(.3)
for w,v in r.items(): v=[x for x in v if x]; print(w,'runs',len(v),'median %.1f ms, least %.1f, most %.1f'%(st.median(v),min(v),max(v)))
print('load %.1f to %.1f'%(min(ld),max(ld)))

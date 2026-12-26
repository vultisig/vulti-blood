# The helpers of mac/ui-shell/helpers.sh in a made-up app and a made-up home: they must go to the app's folder there, and
# not where a test's variable points. Needs programs for this machine: HELPERS_HERE=1 helpers.sh --folder "Vulti Blood Probe" DIR
#   python3 helpers-check.py DIR
import sys, os,socket,struct,subprocess,shutil,tempfile,threading
H = os.path.abspath(sys.argv[1])
t=tempfile.mkdtemp(dir='/tmp'); m=t+'/Vulti Blood Probe.app/Contents/MacOS'; os.makedirs(m)
d=t+'/Library/Application Support/Vulti Blood Probe'; os.makedirs(d)
for f in('vulti-mcp','vulti-native-host'): shutil.copy(f'{H}/{f}',m)
def serve(p,n):
    s=socket.socket(socket.AF_UNIX); s.bind(p); s.listen(4); s.settimeout(20); got=[]
    def r():
        c,_=s.accept(); k=struct.unpack('<I',c.recv(4))[0]; got.append(c.recv(k)); b=b'{"ok":true}'; c.sendall(struct.pack('<I',len(b))+b)
    th=threading.Thread(target=r); th.start(); return th,got
decoy=t+'/decoy.sock'; env={'HOME':t,'PATH':'/usr/bin','VULTI_BROWSER_SOCKET':decoy,'VULTI_AGENT_SOCKET':decoy}
th,got=serve(d+'/browser.sock',1); msg=b'{"type":"query","host":"example.com"}'
r=subprocess.run([m+'/vulti-native-host'],input=struct.pack('<I',len(msg))+msg,capture_output=True,env=env,timeout=30); th.join()
ok = got==[msg] and r.stdout[4:]==b'{"ok":true}'
print('native host goes to the app folder, not the variable:', 'yes' if ok else 'NO')
th,got=serve(d+'/agent.sock',1); msg=b'{"jsonrpc":"2.0","id":1,"method":"ping"}'
r=subprocess.run([m+'/vulti-mcp'],input=msg+b'\n',capture_output=True,env=env,timeout=30); th.join()
ok2 = got==[msg] and r.stdout.strip()==b'{"ok":true}'
print('mcp goes to the app folder, not the variable:', 'yes' if ok2 else 'NO')
shutil.rmtree(t)
sys.exit(0 if ok and ok2 else 1)

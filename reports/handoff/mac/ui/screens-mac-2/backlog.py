import socket,os,errno,tempfile
d=tempfile.mkdtemp(dir="/tmp"); p=d+"/s"
l=socket.socket(socket.AF_UNIX); l.bind(p); l.listen(8); held=[]
for i in range(1,20):
    c=socket.socket(socket.AF_UNIX); c.setblocking(False)
    try: c.connect(p); held.append(c); r="connected"
    except OSError as e: r=errno.errorcode[e.errno]
    print(i,r)
    if r!="connected": break
os.unlink(p); os.rmdir(d)

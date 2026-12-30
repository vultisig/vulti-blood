"""Reconstruct the source comparison manifest from the four pinned trees."""
from hashlib import sha256
import json
import re
import sys
from pathlib import Path

here = Path(__file__).resolve().parent
revs = {
    "iroh-1.7.0": "n0-computer/iroh@21eba9a79aacee3542db5ca2e820c8414e36f26f",
    "blood": "anomalyco/blood@f3fc22cb0beab5bef698feaf274a7d472deb61af",
    "bquic": "deepso7/bquic@fe89e48440800beaf375b17074bf560dd1ab2761",
    "tailcat": "tailscale/tailcat@b9491c13c63925af4119aca70bd21b1691ff3d5b",
    "tailscale": "tailscale/tailscale@6a92f86aceb2",
}

def collect(base):
    files = {}
    functions = {}
    def read(path):
        data = (base/path).read_bytes()
        files[path] = sha256(data).hexdigest()
        return data.decode()
    for key, local in json.loads((here/'functions.json').read_text()).items():
        path, name = key.rsplit('/',1)
        if path.startswith("iroh/"):
            path = path.replace("iroh/quic", "bquic/pkg/bquic")
        elif path.startswith("tls/"):
            path = "blood/pkg/" + path
        else:
            continue
        if name in ("on_raw_key","read_raw_key","spki_key"):
            continue
        text = read(path+".blood")
        i = re.search(r'^(?:priv |pub )?(?:fn|enum) ' + re.escape(name) + r'(?=\(| )', text, re.M).start()
        block = text[i:text.index('\n}',i)+2]
        digest = sha256(block.encode()).hexdigest()
        functions[key] = {"path":path+".blood","sha256":digest}
        if digest != local:
            functions[key]["original"] = block
    msg=read('bquic/pkg/bquic/tls/message.blood')
    constants = re.findall(r'^priv const (?:CLIENT_HELLO|SERVER_HELLO|NEW_SESSION_TICKET|ENCRYPTED_EXTENSIONS|CERTIFICATE|CERTIFICATE_REQUEST|CERTIFICATE_VERIFY|FINISHED): .*$', msg, re.M)
    level = re.search(r'^pub enum Level .*$',read('bquic/pkg/bquic/tls/secrets.blood'),re.M)[0]
    for path,fn in [('disco','ParseMeowPing'),('tailcat','onMeow')]:
        text=read('tailcat/'+path+'.go')
        i=re.search(r'^func (?:\(b \*locoBackend\) )?'+fn+r'\(',text,re.M).start()
        block=text[i:text.index('\n}',i)+2]
        functions[fn]={"path":"tailcat/"+path+".go","sha256":sha256(block.encode()).hexdigest(),
                       "original":block.split('\n\t// The server is ID 1')[0]}
    rust = "iroh-1.7.0/src/tls/verifier.rs"
    text = read(rust)
    i = text.index("    fn verify_server_cert(")
    block = text[i:text.index("\n    }", i)+6]
    functions["verify_server_cert"] = {"path":rust,"sha256":sha256(block.encode()).hexdigest(),"original":block}
    widths = {}
    for name in ('Node','Disco'):
        source = read('tailscale/types/key/'+name.lower()+'.go')
        widths[name] = int(re.search(name+'PublicRawLen = (\\d+)',source)[1])
    return dict(revisions=revs,files=files,functions=functions,constants=constants,level=level,widths=widths)

if __name__ == '__main__':
    actual = collect(Path(sys.argv[1]))
    if actual != json.loads((here/'originals/sources.json').read_text()):
        sys.exit("Originals differ from the pinned files, declarations or excerpts.")
    print("All", len(actual["files"]), "original file hashes and",len(actual["functions"]),"declaration hashes match.")

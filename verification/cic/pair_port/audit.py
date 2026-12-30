"""Reproduce the Rust excerpts used by the compatibility proof."""
import hashlib
import json
from pathlib import Path
import re
import subprocess
import sys

REV = "3f6bfc16e1a3f8523e2858d2e237a0acfd4f8ab8"
PATHS = {
    "pairing": ("from_u8", "to_bytes", "from_bytes", "split_signed", "schedule", "nonce",
                "find_pin", "check_pq", "verify_both", "finish", "respond", "complete", "seal", "open"),
    "unlock": ("combine", "challenge", "contribution"),
    "pq_identity": ("from_bytes", "verify"),
    "group": ("check_ids", "dec", "lagrange_at_zero")
}

def originals(repo):
    files, decls = {}, {}
    for module, names in PATHS.items():
        path = "crates/vulti-core/src/" + module + ".rs"
        data = subprocess.check_output(["git", "-C", repo, "show", REV + ":" + path])
        files[path] = hashlib.sha256(data).hexdigest()
        text = data.decode()
        for name in names:
            m = re.search(r'^( *)(?:pub(?:\(crate\))? )?fn '+name+r'(?=\(|<)', text, re.M)
            end = "\n"+m[1]+"}"
            decls[module+"."+name] = text[m.start():text.index(end,m.start())+len(end)]
        for name,value in re.findall(r'^(?:pub )?const (\w+): [^=\n]+ = ([^;\n]+);',text,re.M):
            if name in ["OFFER_LEN","VERSION","PUBLIC_LEN","SIG_LEN","TAG_LEN","P384_LEN","CT_LEN","EK_LEN","DLEQ_DST"]:
                decls[module+"."+name]=value
    return dict(revision=REV,files=files,declarations=decls)

if __name__ == '__main__':
    ref = json.loads(Path(__file__).with_name('rust.json').read_text())
    if originals(sys.argv[1]) != ref:
        sys.exit("Rust sources or declaration extraction differ from the pinned reference")
    print("Original Vulti",REV,"matches",len(ref["files"]),"files and",len(ref["declarations"]),"declarations.")

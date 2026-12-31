"""Inventory Blood package source and run ordinary checks separately from model proofs."""
import hashlib, os, pathlib, shutil, subprocess, tempfile, sys, json, re
P=pathlib.Path
here=P(__file__).resolve().parent
src=P(os.environ.get('VULTI_ROOT',here.parent)).resolve()/'blood'
packages=sorted(p.parent.relative_to(src).as_posix() for p in src.rglob('package.blood'))
def fingerprint(folder):
    h=hashlib.sha256()
    # `.blood/`, what a build leaves beside its package, is no source.
    for f in sorted(f for f in folder.rglob('*.blood') if f.is_file() and '.blood' not in f.relative_to(folder).parts[:-1]):
        h.update(str(f.relative_to(folder)).encode()+b'\0'+hashlib.sha256(f.read_bytes()).digest())
    return h.hexdigest()
def command(args,cwd):
    try:
        proc=subprocess.run(args,cwd=cwd,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,timeout=240,text=True)
        lines=proc.stdout.strip().splitlines()
        return [proc.returncode, (lines[-1] if proc.returncode==0 else ' '.join(lines[:3]))[:350] if lines else '']
    except subprocess.TimeoutExpired:
        return [124,'timeout']
def run():
    selected=sys.argv[1:] or [p for p in packages if not p.startswith(('ui','apple_','ext/','helpers/','net/')) and not p.endswith('/tools')]
    assert set(selected)<=set(packages)
    results={}
    with tempfile.TemporaryDirectory() as td:
        root=P(td)/'blood'
        shutil.copytree(src,root,ignore=shutil.ignore_patterns('.blood','target'))
        for p in selected:
            folder=root/p
            stub=folder/'crypto/libvulti_crypto.tbd'
            if stub.exists():
                lib=P(os.environ.get('VULTI_CRYPTO_DIR',src.parent/'target/crypto')).resolve()
                # Off macOS crypto-seam/build.sh puts the library itself beside the stub.
                if not (folder/'crypto/libvulti_crypto.so').exists():
                    if not (lib/'libvulti_crypto.dylib').exists():
                        print(json.dumps({p:dict(sha256=fingerprint(src/p),check=[None,'missing crypto library'],test=[1,'not run'])}),flush=True)
                        results[p]={'check':[1]}
                        continue
                    stub.write_text(stub.read_text().replace('@loader_path/../crypto',str(lib)))
            check=command(['blood','check'],folder)
            tests=command(['blood','test','--timeout','120'],folder) if check[0]==0 else [None,'check failed']
            results[p]=dict(sha256=fingerprint(src/p),check=check,test=tests)
            print(json.dumps({p:results[p]}),flush=True)
    return int(any(r['check'][0] or r['test'][0] for r in results.values()))
if __name__=='__main__': sys.exit(run())

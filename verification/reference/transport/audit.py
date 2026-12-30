"""Match certified declarations to upstream sources without changing proof artifacts."""
from pathlib import Path
import argparse
import hashlib
import json
import os
import re
import subprocess
import sys
import tempfile

HERE = Path(__file__).resolve().parent
ROOT = Path(os.environ.get('VULTI_ROOT', HERE.parents[2])).resolve()
CIC = HERE.parents[1] / 'cic'
NET = ROOT / 'blood/net'
QUIC = 'fe89e48440800beaf375b17074bf560dd1ab2761'
TLS = 'f3fc22cb0beab5bef698feaf274a7d472deb61af'
PROVER = 'fe71aaefeb53982af2dd4b32ceaf81782250203c'
PIN = HERE / 'transport.json'
# Each line lists targets plus staged dependencies. Receipt membership separates
# claimed contracts from inputs to those contracts.
FILES = {
    'network': {
        'iroh/quic/varint': 'varint_len MAX_VARINT VarintTooLarge',
        'iroh/quic/congestion': 'min_window initial_window',
        'iroh/quic/messages': 'message_frame_limit MAX_MESSAGE_FRAME',
        'iroh/quic/stream_receive': 'is_worth_raising',
        'iroh/quic/tls/message': 'max_body_len body_of left binders_len Reader SERVER_HELLO CERTIFICATE CERTIFICATE_REQUEST CERTIFICATE_VERIFY FINISHED',
        'iroh/quic/tls/transport_parameters': 'check_range ParameterError',
        'iroh/quic/frame': 'check_data_end may_carry',
        'iroh/quic/error': 'TransportError',
        'iroh/quic/packet': 'PacketKind',
        'iroh/quic/datagram_size': 'smaller_size ETHERNET_DATAGRAM TUNNEL_DATAGRAM',
        'iroh/quic/connection_send': 'BASE_DATAGRAM',
        'iroh/node/handles': 'app_kind',
        'iroh/node/node': 'Kind',
        'wireguard/tunnel': 'is_due',
        'libtailcat/text': 'digit',
        'libtailcat/proxy': 'is_word',
        'tcaddr/tcaddr': 'lower',
        'nacl/nacl': 'made STREAM',
        'tailcat/node': 'relay_limit State JOIN_FOR RELAY_FOR',
    },
    'packet': {'iroh/quic/packet_number': 'packet_number_len', 'iroh/quic/varint': 'MAX_VARINT'},
    'der': {
        'tls/der': 'der_bool der_context der_item_in der_item_shape_ok der_null DerReader.done DerReader.enter DerReader.finish DerReader.new DerReader.over DerReader.peek der_universal_ok DerItem DerReader DER_MAX_DEPTH',
        'tls/types': 'BadDer',
    },
    'tls': {
        'tls/types': 'RecordKind RecordKind.code RecordKind.from_code AEAD_TAG_LEN',
        'tls/record': 'sealed_len RECORD_HEADER_LEN RECORD_MAX_PLAIN RECORD_OVERHEAD KEY_UPDATE_AFTER KEY_UPDATE_RECORD_LEN',
    }
}

def digest(data):
    return hashlib.sha256(data).hexdigest()

def check(ok, msg):
    if not ok:
        raise SystemExit(msg)

def declaration(data, name):
    # Keep attributes, visibility, spacing, comments inside the definition and
    # internal line breaks. Exclude preceding documentation and the final LF.
    lines = data.split(b'\n')
    header = re.compile(rb'^(?:(?:priv|pub) )?(?:fn|enum|struct|const) ' +
                        re.escape(name.encode()) + rb'(?![.\w])')
    i, = [i for i, line in enumerate(lines) if header.match(line)]
    j = lines.index(b'}',i) if lines[i].endswith(b'{') else i
    while i and lines[i-1].startswith(b'@'):
        i -= 1
    return b'\n'.join(lines[i:j+1])

def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument('--bquic', type=Path, help='unpacked bquic tree at '+QUIC)
    ap.add_argument('--record', action='store_true', help='update reviewed baseline from both trees')
    args = ap.parse_args()
    check(not args.record or args.bquic, 'Recording requires --bquic')
    old = {} if args.record else json.loads(PIN.read_text())
    src = (os.environ.get("BLOOD_SRC") or sys.exit("Set BLOOD_SRC to a clone of github.com/anomalyco/blood with the pinned commits"))
    def git(rev, path):
        return subprocess.check_output(['git','-C',src,'show',rev+':'+path])
    report = dict(bquic=QUIC, blood=TLS, proof_branch=PROVER, files={}, suites={})
    if args.bquic and (args.bquic/'.git').exists():
        check(subprocess.check_output(['git','-C',args.bquic,'rev-parse','HEAD']).decode().strip()==QUIC,
              'Wrong bquic checkout')
    check(QUIC in (NET/'iroh/THIRD-PARTY.md').read_text(), 'bquic provenance changed')
    check('v0.0.23' in (NET/'tls/package.blood').read_text(), 'TLS provenance changed')
    check(PROVER in (CIC/'run.sh').read_text(), 'proof branch changed')
    def stage(script, *params):
        subprocess.run([sys.executable,'-B',CIC/script, ROOT, *params],check=True)
    with tempfile.TemporaryDirectory() as tmp:
        tmp=Path(tmp)
        for suite,group in FILES.items():
            cert=CIC/(suite if suite in ('packet','network') else 'evidence')/suite
            log=cert.with_suffix('.log').read_text()
            rows=re.findall(r'^PROVED (?:vproof|tls)\.(\S+) \[pCIC total\]: goals=(\d+)/(\d+)',log,re.M)
            targets={name:int(a) for name,a,b in rows if a==b}
            check('BOUNDARY ok=true' in log and len(rows)==len(targets) and targets, 'Incomplete '+suite)
            check(cert.with_suffix('.recheck').read_text().startswith('PROOF_OK format=bproof.v1 strict=true '),'Missing strict verdict')
            details=dict(certificate=digest(cert.with_suffix('.bproof').read_bytes()), declarations={})
            report['suites'][suite]=details
            work=tmp/suite
            (work/'apps/vproof').mkdir(parents=True)
            if suite in ('packet','network'):
                stage(suite+'/stage.py',work,*targets)
                staged=(work/'apps/vproof/body.blood').read_bytes()
            elif suite=='tls':
                for path in ('pkg/tls/specs/record_spec.blood','pkg/tls/proofs/record.proof'):
                    f=tmp/'branch'/path
                    f.parent.mkdir(parents=True,exist_ok=True)
                    f.write_bytes(git(PROVER,path))
                stage('tls.py',tmp/'branch',work)
                staged=(work/'pkg/tls/body.blood').read_bytes()
            else:
                check('cp "$root/blood/net/tls/der.blood" pkg/tls/der.blood' in (CIC/'run.sh').read_text(),'DER staging changed')
                staged=(NET/'tls/der.blood').read_bytes()+b'\n'+git(PROVER,'pkg/tls/types.blood')
            details['staged_sha256']=digest(staged)
            for file, names in group.items():
                path=file+'.blood'
                local=(NET/path).read_bytes()
                files=report['files'].setdefault(path,dict(local=digest(local)))
                is_quic=file.startswith('iroh/quic/')
                is_tls=file.startswith('tls/')
                original=None
                if is_quic or is_tls:
                    upstream=path.replace('iroh/quic/','pkg/bquic/') if is_quic else 'pkg/'+path
                    if is_tls:
                        original=git(TLS,upstream)
                        branch=git(PROVER,upstream)
                        check(branch==original,'Proof branch drift: '+path)
                    elif args.bquic:
                        original=(args.bquic/upstream).read_bytes()
                    files.update(path=upstream, upstream=digest(original) if original else old['files'][path]['upstream'])
                for name in names.split():
                    item=declaration(local,name)
                    check(item==declaration(staged,name),'Staged declaration changed: '+name)
                    row=dict(file=path,local=digest(item))
                    if is_quic or is_tls:
                        row['upstream']=digest(declaration(original,name)) if original else old['suites'][suite]['declarations'][name]['upstream']
                        check(row['upstream']==row['local'], 'Source declaration mismatch: '+name)
                    if name in targets:
                        row['goals']=targets.pop(name)
                    details['declarations'][name]=row
            check(not targets,'Unmapped targets: '+str(targets))
        std = {
            "std/bytes.blood": ["std.bytes.Span"],
            "std/core.blood": ["std.num.min", "std.num.max"],
            "std/option.blood": ["std.Option"],
            "std/result.blood": ["std.Result"],
        }
        report['std'] = {}
        for path, names in std.items():
            original,branch = (git(rev,path) for rev in (TLS,PROVER))
            for name in names:
                a,b = declaration(original,name),declaration(branch,name)
                check(a==b,'Standard declaration mismatch: '+name)
                report['std'][name] = dict(path=path,blood=digest(a),proof_branch=digest(b))
    if args.record:
        PIN.write_text(json.dumps(report,sort_keys=True,indent=2)+'\n')
    else:
        check(old==report,'Transport audit mismatch. Inspect source, staging and evidence before updating.')
    for suite, group in report['suites'].items():
        rows=group['declarations']
        same=[k for k,v in rows.items() if v.get('upstream')==v['local']]
        targets=[k for k in rows if 'goals' in rows[k]]
        direct=[k for k in same if k in targets]
        n=sum(rows[k]['goals'] for k in direct)
        print(f'{suite}  {len(direct)}/{len(targets)} identical certified functions, {n} goals, {len(same)-len(direct)} matching support declarations')
        for k,v in rows.items():
            if k not in same and ('goals' in v or 'upstream' in v):
                print(' ', k, 'changed' if 'upstream' in v else 'no mapped Blood original')
    matching = {(row['file'],name):row for group in report['suites'].values()
                for name,row in group['declarations'].items() if 'upstream' in row}
    count = sum('goals' in row for row in matching.values())
    goals = sum(row.get('goals',0) for row in matching.values())
    print(f'Total  {count} identical certified functions, {goals} existing goals, {len(matching)-count} distinct support declarations')
    print(f"Standard library  {len(report['std'])} identical declarations across Blood revisions")
    print('Compared bquic source' if args.bquic else 'Checked cached bquic declaration hashes')
    print('Compared original Blood and proof branch via Git')

if __name__ == '__main__':
    main()

"""Stage just the local TLS functions referenced by upstream record specs."""
from pathlib import Path
import shutil,sys
root,up,out=map(Path,sys.argv[1:])
src=root/'blood/net/tls'
pkg=out/'pkg/tls'
pkg.mkdir(parents=True)
for sub,name in [('specs','record_spec.blood'),('proofs','record.proof')]:
    (pkg/sub).mkdir()
    shutil.copyfile(up/'pkg/tls'/sub/name,pkg/sub/name)
(pkg/'package.blood').write_text('''Package {
    name: "tls"
    caps: []
    test_deps: [Dep { name: "verify" }]
    batches: [
        Batch { name: "tls", include: ["pkg/tls/body.blood"] }
        Batch { name: "specs", marks: [.Test, .Leaf], include: ["pkg/tls/specs/*_spec.blood"] }
    ]
}
''')
types=(src/'types.blood').read_text()
record=(src/'record.blood').read_text()
lines=(types+'\n'+record).splitlines()
body=['namespace tls']
for name in ['AEAD_TAG_LEN','RECORD_HEADER_LEN','RECORD_MAX_PLAIN','RECORD_OVERHEAD','KEY_UPDATE_AFTER','KEY_UPDATE_RECORD_LEN']:
    line,=[s for s in lines if 'const '+name+':' in s]
    body.append(line)
i=types.index('@derive(Eq, Show, Copy)\npub enum RecordKind ')
body.append(types[i:types.index('\n}',types.index('pub fn RecordKind.from_code(',i))+2])
i=record.index('pub fn sealed_len(')
body.append(record[i:record.index('\n}',i)+2])
(pkg/'body.blood').write_text('\n'.join(body)+'\n')

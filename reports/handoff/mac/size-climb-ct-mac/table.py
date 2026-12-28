"""table.py: the 165 functions one by one -> list.tsv"""
import re,subprocess,csv
cl={}
for l in open('full.tsv'):
    p=l.rstrip('\n').split('\t'); cl[re.sub(r'\d* *$','',p[0]),p[1]]=p
rows={p[1]:p for p in cl.values()}
kind={};
for l in open('same-base-q.txt'):
    m=re.match(r'\s+(differs|gone|new)\s+(\S+)',l)
    if m: kind.setdefault(m[2],m[1])
def sh(n): return re.sub(r'_[0-9a-f]{16,}$','',re.sub(r'^_?blood\$','',n))
S={ # secret-handling: what the difference is
'mlkem_mlkem.decaps_internal':'SHA3-512/SHAKE256 finish and ring multiply inlined or put out of line; the 9 new branches test the hash state\'s own flags and fill length',
'mlkem_mlkem.decode_bits':'one loop laid out otherwise; new branch on the width d (public constant)',
'mlkem_mlkem.encode_bits':'as decode_bits: new branch `d == 12`, the rest loop counters',
'mlkem_mlkem.encode_poly':'loop unrolled otherwise; new branch is a loop counter, one more a length check',
'mlkem_mlkem.kpke_decrypt':'subtract/reduce steps in line or not; same branches (lengths)',
'mlkem_mlkem.ntt':'one layer less written out: new branches are loop counters (3,904 bytes for 4,608)',
'mlkem_mlkem.sub_from':'order and unrolling; loop counter only','mlkem_mlkem.to_mont':'order and unrolling; loop counter only',
'mlkem_mlkem.keygen_internal':'new by name: was in line in its caller; branches on argument lengths',
'mlkem_mlkem.kpke_keygen':'new by name: was in line; branches on hash-state flags and buffer lengths',
'std.crypto.AesGcmKey.open':'now a jump to gcm_open_precomputed, which was in line','std.crypto.gcm_open_precomputed':'new by name: was in line; branches on lengths and on the accept/refuse answer',
'std.crypto.gcm_open_hw':'new by name: was in line; branches on lengths, on "is the hardware there", and on the accept/refuse answer after the whole tag is compared; indexes are lengths and counters',
'std.crypto.Secret.init_with':'copy in line; branches on length','std.crypto.Secret.wipe':'wipe in line or called; branches on length','std.crypto.Secret.zeroize':'as wipe','std.crypto.secret_guard':'new by name; no branch',
'std.crypto.SipKey.random':'registers only','std.crypto.HmacSha256.finish':'gone: in line in its callers','std.crypto.hmac_sha256_finish_outer':'gone: in line in its callers',
'std.crypto.Sha256.new':'new by name: sets constants','std.crypto.Shake128.update':'new by name: copies by length',
'vulti_app_key_shares.p256.drbg_step':'HMAC finish called, not in line: 4 flag branches fewer','vulti_app_key_shares.p256.sign_frame':'HMAC/DRBG steps called, not in line: 2 branches fewer',
'vulti_app_key_shares.p256.sign_with':'conditional subtract called (csel, no branch) instead of reduce_small in line','vulti_app_key_shares.p256.csel':'new by name: masks, no branch','vulti_app_key_shares.p256.reduce_small':'gone: in line (one select, no branch)',
'vulti_app_key_shares.p256.Scalar.from_bytes':'calls scalar_of instead of scalar_into; the same one branch on the range check\'s answer',
'vulti_app_key_shares.p384.Scalar.from_u64':'new by name; no branch','vulti_app_key_shares.p384.Scalar.invert':'new by name; no branch (the ladder is in the function it calls, unchanged)',
'vulti_app_key_shares.p384.scalar_of_digest':'copy called, not in line: 5 length branches fewer',
'vulti_app_key_shares.c384.scalar':'calls Scalar.from_bytes, was in line; the same one branch on the range check\'s answer','vulti_app_key_shares.c384.hash_to_scalar':'copies in line or called; branches on lengths','vulti_app_key_shares.c384.scalar_of_json':'as c384.scalar',
'vulti_app_key_shares.c384.put_scalar_json':'calls to_bytes; branches on the text buffer\'s room. It writes a share as decimal digits, whose number depends on the byte, in base too','vulti_app_key_shares.ced.scalar':'called or in line; the same two range branches','vulti_app_key_shares.ced.scalar_of_json':'new branches: is it a list, has it 32 entries',
'vulti_app_key_shares.s384.Dealt.release':'the wipe loop over the shares is in line; branches on their number','vulti_app_key_shares.s384.deal':'polynomial steps called; new branches are loop counters over people and coefficients','vulti_app_key_shares.s384.dkg_deal':'same branches; calls instead of copies','vulti_app_key_shares.s384.prove':'same branches; copies','vulti_app_key_shares.s384.key_share_of':'reading of a share\'s JSON: new branches on counts and buffer room','vulti_app_key_shares.s384.wipe_all':'same branches (count)','vulti_app_key_shares.s384.KeyShare.has_root':'gone: in line; tests whether there is a root share, not its value',
'vulti_app_key_shares.sed.key_share_of':'sjson steps in line: branches on JSON kinds, field presence, list lengths, "is the number under 256"','vulti_app_key_shares.sed.wipe_all':'same branches (count)',
'vulti_app_key_shares.frost.scalar.r1':'gone: a constant','vulti_app_key_shares.frost.scalar.zero':'gone: a constant','vulti_app_key_shares.frost.scalar.words':'gone: in line; its branches were bounds checks',
'vulti_app_seal.Scalar.to_bytes':'jumps to bytes_of; the one branch is the length','vulti_app_seal.Scalar.wipe':'gone: in line','vulti_app_seal.open_with_device':'copies called; new branches: length of an argument, and the answer of the key agreement','vulti_app_seal.open_with_shared':'the key derivation is called (`seal.cipher`), was in line; new branch: has the buffer room','vulti_app_seal.open_with_x':'same branches; copies','vulti_app_seal.seal':'same branches; copies',
'vulti_app_sshroot.frost.commit':'no branch in either','vulti_app_sshroot.frost.sign_frame':'same branches but one: has a list to be freed','vulti_app_sshroot.frost.KeyPackage.wipe':'new by name; no branch','vulti_app_sshroot.root.cosign':'same branches','vulti_app_sshroot.root.key_package':'same branches','vulti_app_sshroot.root.Parts.new':'gone: a constant',
'vulti_app_vault.pqid.mldsa.keygen_internal':'hash finish called: 3 branches fewer','vulti_app_vault.pqid.mldsa.message_rep':'hash finish called: 4 branches fewer','vulti_app_vault.pqid.mldsa.sample_in_ball':'same branches; c-tilde is in the signature (public)','vulti_app_vault.pqid.mldsa.sign_mu':'calls bzero and copy; same branches','vulti_app_vault.pqid.mldsa.Entries.zero':'gone: in line',
'vulti_app_vault.seal3.ready_one':'the copy of the expanded key is in line: 6 more branches and 8 indexes, all on its length',
}
P=[(r'picture','image code: draws the picture a key is hidden in, or reads it back. Branches, divisions and lookups by pixel and random value in base and tip alike; never constant time, and says no such thing. Not judged further','image'),
(r'\.sjson\.','JSON reader: branches on the text\'s characters in base and tip alike (a share\'s JSON passes through it); in line or called differently','text'),
(r'std\.crypto\.(ed_|fe_)','Ed25519 signature check, public input by name and use','no'),
(r'sample_ntt|gen_matrix','expands the public seed rho: rejection sampling, public','no'),
(r'lagrange_at_zero|id_scalar','works on people\'s numbers, public','no'),
(r'c384\.point|points_of|public_shares_of|Points\.keys|frost\.(aggregate|session|element)|is_identity_mask|PqPublic|verify_prehash|der_','public keys, commitments and signatures only','no'),
(r'passkey|sshroot\.ssh|blob\.trim','names, addresses and public-key text','no')]
out=open('list.tsv','w'); out.write('function\tbase to tip\thandles a secret\t(instructions, conditional branches, divisions, indexed loads/stores, selects) base\ttip\twhat the difference is\n')
import collections; t=collections.Counter(); miss=[]
for n,k in sorted(kind.items(),key=lambda x:sh(x[0])):
    s=sh(n)
    if s in S: a,b='yes',S[s]
    else:
        for r,x,y in P:
            if re.search(r,s): a,b=y,x; break
        else: a,b='?','?'; miss.append(s)
    r=next((rows[x] for x in rows if x==n or x==re.sub(r'^_blood\$','',n) ),None) or next((rows[x] for x in rows if sh(x)==s),['','','',''])
    t[k,a]+=1; out.write('\t'.join([s,k,a,r[2],r[3],b])+'\n')
print(t,miss,len(kind))

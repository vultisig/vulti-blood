import sys,glob
n=0
for p in glob.glob(sys.argv[1]+'/apple/**/*.swift',recursive=True):
    s=open(p).read(); t=s.replace(', .completeFileProtectionUnlessOpen','').replace(', .completeFileProtection]',']')
    if s!=t: n+=1; open(p,'w').write(t)
print('unprotected',n,'files in the scratch copy')

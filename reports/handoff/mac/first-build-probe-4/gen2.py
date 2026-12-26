import re
X='/private/tmp/claude-501/s/599319929471/scratchpad/mac3/a4/xfer/'; S='/private/tmp/claude-501/s/599319929471/scratchpad/mac3/a4/scripts/'
def w(n,b,h=None):
    L=['wait\tlocked\t8','axout\tAXEnhancedUserInterface','sleep\t0.4']
    if h: L=[l.replace('picture.png',h[0]).replace('blood test one',h[1]) for l in open(S+'head.txt').read().strip().split('\n')][:11]
    open(S+n+'.txt','w').write('\n'.join(L+[l.strip().replace(' ¦ ','\t').replace(' ¦','\t').replace('X/',X) for l in b.strip().split('\n')]+['end'])+'\n')
A=('picture.png','blood test one'); B=('picture2.png','other test two')

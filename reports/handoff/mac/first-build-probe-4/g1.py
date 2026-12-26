exec(open('gen2.py').read())
s=open(S+'cA.txt').read(); s=s.replace('press\tDone\nsleep\t4\nwaitquick','press\tDone\nsleep\t0.5\nnav\tback\nsleep\t4\nwaitquick'); s=re.sub(r'type\t#0 ¦\n','press\tClear\n',s); open(S+'cA.txt','w').write(s)
w('m2uA','''press ¦ Unlock
wait ¦ namefalse ¦ 3
sleep ¦ 0.4
type ¦ Vault name ¦ two test one
press ¦ Unlock
wait ¦ hosting ¦ 10
savekey ¦ X/u2.png
wait ¦ unlocked,failed,finished ¦ 25
sleep ¦ 1
state
tree
sleep ¦ 2''')
w('m2uB','''waitfile ¦ X/u2.png ¦ 30
drop ¦ X/u2.png
wait ¦ unlocked,failed,finished ¦ 15
sleep ¦ 1
state
tree
sleep ¦ 2''')
w('syA','''sleep ¦ 0.6
state
rows
additem ¦ wifi ¦ ShareNet ¦  ¦ ssid=ShareNet ¦ password=net pass 5
additem ¦ note ¦ Shared note ¦ 
additem ¦ card ¦ Shared card ¦  ¦ number=4242424242424242 ¦ cardholder=Ada Example ¦ expiry=12/30 ¦ cvv=123
files ¦ X/hello.txt
press ¦ Save
sleep ¦ 1
nav ¦ back
sleep ¦ 1
state
sharekind ¦ wifi ¦ on
shareall ¦ on
nav ¦ settings
sleep ¦ 0.6
press ¦ Sharing
sleep ¦ 0.8
tree
press ¦ Test Mac B
sleep ¦ 0.8
tree
sleep ¦ 12''',A)
w('syB','''sleep ¦ 1
tree
sleep ¦ 16
type ¦ #0 ¦ ShareNet
press ¦ Get
sleep ¦ 1.5
tree
type ¦ #0 ¦ Shared note
press ¦ Get
sleep ¦ 1.5
tree
type ¦ #0 ¦ hello
press ¦ Get
sleep ¦ 1.5
tree
type ¦ #0 ¦ login.bridge.example
press ¦ Get
sleep ¦ 1.5
tree
state''')

exec(open('gen2.py').read())
w('rs2','''press ¦ Scan
sleep ¦ 0.5
drop ¦ X/picture.png
wait ¦ emergencyopen ¦ 20
sleep ¦ 0.4
type ¦ Vault name ¦ blood test one
press ¦ Open
wait ¦ restoreoffer ¦ 5
sleep ¦ 0.5
restorechosen ¦ X/ext3.backup
wait ¦ checkkey ¦ 5
sleep ¦ 0.5
drop ¦ X/code.png
sleep ¦ 1
type ¦ Passphrase ¦ test phrase nine lamps
press ¦ Check
wait ¦ unlocked ¦ 15
sleep ¦ 1
state
rows
tree''')
w('it','''additem ¦ card ¦ Quick card ¦  ¦ number=4111111111111111 ¦ cardholder=Ada Example ¦ expiry=12/30 ¦ cvv=123
additem ¦ wifi ¦ QuickNet ¦  ¦ ssid=QuickNet ¦ password=net pass 5
additem ¦ identity ¦ Quick ID ¦ X/photo1.png ¦ number=ID77
additem ¦ secret ¦ Quick key ¦  ¦ key=sk-quick-1
dropfiles ¦ X/hello.txt
sleep ¦ 0.6
press ¦ Lock
wait ¦ locked ¦ 5
sleep ¦ 0.6
type ¦ #0 ¦ Quick card
press ¦ Get
sleep ¦ 1.2
tree
press ¦ Clear
sleep ¦ 0.3
type ¦ #0 ¦ Quick ID
press ¦ Get
sleep ¦ 1.2
tree
press ¦ Clear
sleep ¦ 0.3
type ¦ #0 ¦ Quick key
press ¦ Get
sleep ¦ 1.2
tree
press ¦ Clear
sleep ¦ 0.3
type ¦ #0 ¦ hello
press ¦ Get
sleep ¦ 1.2
tree
press ¦ Clear
sleep ¦ 0.3
type ¦ #0 ¦ QuickNet
press ¦ Get
sleep ¦ 1.2
press ¦ Show QR
sleep ¦ 0.8
tree''',A)

exec(open('gen2.py').read())
w('spA','''sleep ¦ 8
press ¦ 1 saved login to review
sleep ¦ 0.8
tree
press ¦ Update
sleep ¦ 1
press ¦ Back
sleep ¦ 0.6
nav ¦ mode:files
sleep ¦ 0.5
press ¦ Shared note
sleep ¦ 0.8
tree
sleep ¦ 12''',A)
w('spB','''sleep ¦ 22
state
leave
state
tree
getq ¦ codes.example ¦ plain ¦ 0''')
w('nk','''nav ¦ settings
sleep ¦ 0.6
press ¦ Backup and export
sleep ¦ 0.6
press ¦ Make a new code and key
wait ¦ emergencyformfalse,emergencyformtrue ¦ 15
sleep ¦ 0.6
tree
type ¦ Passphrase ¦ new phrase eleven keys
type ¦ Repeat passphrase ¦ new phrase eleven keys
press ¦ Make code
wait ¦ emergencykey ¦ 20
savekey ¦ X/ncode.png
press ¦ Next
wait ¦ emergencypicture ¦ 10
sleep ¦ 0.6
press ¦ picture 3
waitpicture ¦ 30
savekey ¦ X/npic.png
press ¦ Check both
wait ¦ checkkey ¦ 5
sleep ¦ 0.4
drop ¦ X/ncode.png
sleep ¦ 0.6
type ¦ Passphrase ¦ new phrase eleven keys
press ¦ Check
sleep ¦ 1.5
drop ¦ X/npic.png
sleep ¦ 3
state
tree
sleep ¦ 1''',A)
w('nk2','''press ¦ Unlock
wait ¦ keyopen ¦ 3
sleep ¦ 0.3
drop ¦ X/picture.png
wait ¦ emergencyopen ¦ 20
sleep ¦ 0.4
type ¦ Vault name ¦ blood test one
press ¦ Open
sleep ¦ 2
state
tree
press ¦ Done
sleep ¦ 0.5
press ¦ Unlock
wait ¦ keyopen ¦ 3
sleep ¦ 0.3
drop ¦ X/npic.png
wait ¦ emergencyopen ¦ 20
sleep ¦ 0.4
type ¦ Vault name ¦ blood test one
press ¦ Open
wait ¦ unlocked ¦ 10
state
rows
press ¦ Lock
wait ¦ locked ¦ 5
sleep ¦ 0.4
press ¦ Unlock
wait ¦ keyopen ¦ 3
sleep ¦ 0.3
drop ¦ X/ncode.png
sleep ¦ 1
tree
type ¦ Passphrase ¦ new phrase eleven keys
type ¦ Vault name ¦ blood test one
press ¦ Open
wait ¦ unlocked ¦ 10
state''')
w('rs1','''press ¦ Scan
sleep ¦ 0.5
drop ¦ X/picture.png
wait ¦ emergencyopen ¦ 20
sleep ¦ 0.4
type ¦ Vault name ¦ blood test one
press ¦ Open
sleep ¦ 2
state
tree
restorechosen ¦ X/ext3.backup
state
tree''')
w('wd','''wipestore
state
tree''',('picture.png','not the real name'))

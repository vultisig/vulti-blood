exec(open('gen2.py').read())
w('lkA','''sleep ¦ 8
addlogin ¦ lockedsync.example ¦ lee ¦ Locked pass 6 f
additem ¦ note ¦ Locked sync note ¦
sleep ¦ 22
tree''')
w('lkB','''sleep ¦ 12
getq ¦ lockedsync.example ¦ plain ¦ 1
tree
sleep ¦ 5
getq ¦ lockedsync.example ¦ plain ¦ 1
sleep ¦ 8
getq ¦ lockedsync.example ¦ plain ¦ 1
press ¦ Inbox
sleep ¦ 0.8
tree''')
w('szA','''sleep ¦ 0.6
shareall ¦ off
sharekind ¦ wifi ¦ on
state
nav ¦ settings
sleep ¦ 0.6
press ¦ Sharing
sleep ¦ 0.8
tree
sleep ¦ 14''',A)
w('szB','''sleep ¦ 16
getq ¦ ShareNet ¦ plain ¦ 1
getq ¦ login.bridge.example ¦ plain ¦ 0
getq ¦ Shared note ¦ plain ¦ 0''')
w('smA','''sleep ¦ 0.6
shareall ¦ on
nav ¦ add
sleep ¦ 0.6
type ¦ #0 ¦ codes.example
type ¦ #1 ¦ cody
type ¦ #2 ¦ Codes pass 4 d
press ¦ Enter setup key
sleep ¦ 0.5
type ¦ #0 ¦ JBSWY3DPEHPK3PXP
press ¦ Add
sleep ¦ 0.5
press ¦ Save
sleep ¦ 1
state
sleep ¦ 32
tree
press ¦ Share
sleep ¦ 2
sleep ¦ 22
rows
tree
nav ¦ settings
sleep ¦ 0.6
press ¦ Activity
sleep ¦ 0.6
tree''',A)
w('smB','''sleep ¦ 17
type ¦ #0 ¦ codes.example
press ¦ Get
sleep ¦ 1.5
tree
press ¦ Ask for code
sleep ¦ 1
tree
sleep ¦ 16
tree
press ¦ Clear
sleep ¦ 0.5
type ¦ #0 ¦ Shared note
press ¦ Get
sleep ¦ 1.5
press ¦ Edit
sleep ¦ 0.8
tree
note ¦ added by the member\\n
sleep ¦ 0.5
press ¦ Save
sleep ¦ 1
tree
errorsaid
addlogin ¦ membernew.example ¦ mel ¦ Member pass 2 b
sleep ¦ 14''')

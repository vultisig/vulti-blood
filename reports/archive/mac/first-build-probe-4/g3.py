exec(open('gen2.py').read())
w('snA','''sleep ¦ 0.6
sleep ¦ 27
tree
press ¦ Share
sleep ¦ 8
tree''',A)
w('snB','''sleep ¦ 17
type ¦ #0 ¦ codes.example
press ¦ Get
sleep ¦ 1.5
press ¦ Ask for code
sleep ¦ 14
tree''')
w('soA','''sleep ¦ 14
tree
nav ¦ mode:files
sleep ¦ 0.5
tree
press ¦ to review
sleep ¦ 0.8
tree
sleep ¦ 2
press ¦ Update
sleep ¦ 1
tree''',A)
w('soB','''sleep ¦ 24''')

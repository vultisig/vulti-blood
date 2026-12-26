exec(open('gen2.py').read())
w('px','''nav ¦ mode:passwords
nav ¦ sortby:retired
sleep ¦ 0.5
rows
nav ¦ sortby:site
sleep ¦ 0.4
openentry ¦ login.bridge.example
sleep ¦ 0.5
press ¦ Edit
sleep ¦ 0.6
type ¦ #2 ¦ First new pass 1
press ¦ Save
sleep ¦ 0.8
press ¦ Password history
sleep ¦ 0.8
tree
nav ¦ back
sleep ¦ 0.3
nav ¦ filter:files
sleep ¦ 0.4
rows
tree
nav ¦ filter:all
press ¦ Lock
wait ¦ locked ¦ 5
sleep ¦ 0.5
press ¦ Scan
sleep ¦ 0.6
drop ¦ X/fido.png
sleep ¦ 1.5
state
tree''',A)
w('lang','''sleep ¦ 0.6
tree
nav ¦ settings
sleep ¦ 0.6
find ¦ Entsperren
tree''')

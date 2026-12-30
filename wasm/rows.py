#!/usr/bin/env python3
"""The table of reports/wasm/demo.md: the 221 features of reports/handoff/mac/baseline-features.md, each with what the demo has of it.
W works, and a walk went there; R works by the app's own code, and no walk went there; S a stand-in, walked; T a stand-in, not walked;
N not possible in a page; X not in the app, as decided. After the letter: the walk's name in test.cjs, or why."""
import re
from collections import Counter
from pathlib import Path
ROOT = Path(__file__).resolve().parent.parent
D = """
1 W forms, by the (?); it does not open by itself at the first start
2 W code, two, three
3 W hand
4 W alone (KEYS)
5 W hand
6 W three
7 W three
8 W later
9 W forms
10 R
11 N nothing here can make a device's key wrong
12 W the demo's keys are software keys: the mark is always there
13 W hand, three
14 W three: each of the devices scans
15 W alone (KEYS)
16 X
17 W drops, code, two
18 T the camera's example of a passkey code
19 W later
20 S camera: "Refuse the camera"
21 R
22 W rows
23 S system: "15 minutes pass". Ten more for a question: by the app's code
24 S system: Sleep, Lock screen, Other account
25 S closes. With the SSH agent on: not walked
26 N a page is one copy
27 W later
28 W hand
29 W gets
30 W gets: held, it shows nothing of the real vault
31 W hand, locked
32 W clipboard (LONG); at quit: not walked
33 R
34 W locked
35 W gets, a Wi-Fi network; the others: not walked
36 R
37 R
38 W hand
39 W locked, gets: a login, a card; a note's form opens
40 W drops
41 W all
42 R
43 R
44 R
45 W hand
46 W files
47 W logins: the menu, and Retired
48 R
49 R
50 W logins
51 R
52 R
53 W rows, files
54 W member, rows
55 W files, scans, notes, sshes
56 R
57 W three
58 W hand
59 W logins
60 W logins
61 W logins
62 W logins
63 W forms
64 W forms
65 W forms; agent: set by an agent
66 W reader
67 W logins
68 W logins
69 T the page says which site would open
70 W forms
71 R
72 W reader, logins
73 R
74 W health; the bar itself: not looked at
75 W hand, logins
76 S camera
77 W logins
78 W forms
79 R
80 W hand, guide
81 R
82 R
83 S camera: "Open a 2FA link"
84 S codes
85 R
86 S autofill: made by the app's own `app.fill`, over a made-up website
87 S autofill: the website checks the signature
88 R
89 W forms, scans
90 S scans: only of the page's example picture. No browser reads text in a picture
91 W dates: the browser's field for a date
92 S scans: the same
93 S camera
94 W camera
95 R its form opens (sshes)
96 R
97 W forms
98 W scans: the picture that was read is kept
99 W files, drops
100 R
101 S files: Quick Look for pictures and texts, by the page. A PDF is given to the visitor, and has no small picture
102 R
103 W papers: deleted; its form opens
104 W files, drops. The Dock and "Open With": not possible
105 S papers, alone (KEYS): Photos is a file or an example. "Photo from iPhone" is a file: not walked
106 R
107 W notes
108 W notes: bold, checklist; the others not walked
109 R
110 S papers
111 W notes: the menu opens
112 W files, papers
113 W files
114 W files, both ways
115 W scans
116 X
117 S backup: it leaves the shelf
118 X
119 W backup
120 W backup
121 W backup
122 S alone (KEYS): the folder is the page's shelf
123 R
124 W two, alone (KEYS)
125 W code, picture (KEYS)
126 W picture (KEYS, LONG)
127 W pulled, code
128 W code, picture (KEYS)
129 W hand, code
130 W picture (LONG)
131 R
132 W alone (KEYS)
133 W code, picture (KEYS)
134 R
135 R
136 R
137 R
138 W rows
139 R
140 W decoy
141 R
142 R
143 W member
144 R
145 W member. "Send code": to the clipboard
146 W member
147 W member
148 W member
149 S accounts: "Second account"
150 W bots
151 R
152 R
153 R
154 W later
155 W later
156 W later
157 R
158 R
159 W more
160 R
161 W settings: "Software"
162 W settings
163 W three
164 R
165 N the devices are in one page: no relay, no other network
166 W three
167 W files
168 R
169 W locked: opened
170 T the page says that a reminder is set
171 W locked
172 N no co-signer can join: the watch is a sketch
173 N the same
174 X
175 S sshes: the switch. A Mac's socket is the page's own door
176 T said by the page; no item in a menu bar
177 S sshes: the key is the stand-in's, in memory
178 S sshes
179 R
180 S sshes: the server checks the signature
181 S sshes: "Sign once"; the others not walked
182 S more: the steps open; Chrome and Firefox are "there"
183 S extension
184 S extension
185 S extension
186 S extension
187 S extension
188 T
189 T
190 S extension: by its key; from a picture on the website: not there
191 T
192 T the same popup; Safari itself: not possible
193 N no other program can reach the page
194 T the page says what would open
195 S autofill
196 T
197 T
198 S agent: no helper to install; the same 20 tools
199 W agent
200 W agent
201 S agent, with the website of the extension
202 T
203 S agent: the label; the others not walked
204 T
205 T
206 S bots: Phone 2 stands for the bot's computer
207 S bots
208 W health
209 R
210 R
211 S health: a list of 20 bad passwords in the page, and nobody is asked
212 W settings
213 W settings
214 X
215 W help
216 W help
217 W more: Privacy; help: Docs. From the site's own file, without its pictures; Terms: not opened
218 R
219 W tongues: eleven; light and dark by the visitor's system
220 N the devices have fixed sizes
221 W reader: Escape, Return; a note's: not walked
"""
src = (ROOT / "reports/handoff/mac/baseline-features.md").read_text()
names = {int(m[1]): m[2].strip().replace("|", "/") for m in re.finditer(r"^\| (\d+) \| (.*?) \|", src, re.M)}
rows = {int(l.split()[0]): (l.split()[1], " ".join(l.split()[2:])) for l in D.strip().splitlines()}
assert sorted(names) == sorted(rows) == list(range(1, 222)), set(names) ^ set(rows)
SAY = {"W": "works", "R": "works, not walked", "S": "stand-in", "T": "stand-in, not walked", "N": "not possible", "X": "not in the app"}
n = Counter(k for k, _ in rows.values())
out = ["| " + " | ".join(f"{SAY[k]}: **{n[k]}**" for k in "WRSTNX") + " |", "|" + "---|" * 6, "", "| | Feature | In the demo | The walk, or why |", "|---|---|---|---|"]
out += [f"| {i} | {names[i]} | {SAY[rows[i][0]]} | {rows[i][1]} |" for i in sorted(rows)]
p = ROOT / "reports/wasm/demo.md"; t = p.read_text(); a, z = "<!-- rows.py -->\n", "<!-- /rows.py -->"
assert a in t and z in t
p.write_text(t[:t.index(a) + len(a)] + "\n".join(out) + "\n" + t[t.index(z):])
print({SAY[k]: v for k, v in n.items()}, sum(n.values()))

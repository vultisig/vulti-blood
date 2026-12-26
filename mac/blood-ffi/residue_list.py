#!/usr/bin/env python3
"""The file residue_list.c reads: a made-up vault as a frame, questions, and the
patterns (residue_look.h) of its texts: as typed, and `folded` as a list compares them.

  residue_list.py > file"""
from struct import pack


def s(t): b = t.encode(); return pack("<I", len(b)) + b
def plain(name, b): print(name, bytes(b).hex())


TEXTS = {
    # Never in the list's answers, nor kept by it.
    "password": "Hidden Password Of Nobody Made Up 01", "code": "JBSWY3DPEHPK3PXPJBSWY3DPEHPK3PXP", "login.notes": "Hidden Notes Of A Login Made Up 02",
    "old": "Hidden Old Password Here Made Up 03", "card.number": "4929 1234 5678 9012 3456 7891 2345", "wifi.secret": "Hidden Wifi Password Is Made Up 04", "file.key": "Hidden Key Of A Blob Is Made Up 05", "passkey": "Hidden Passkey Key Bytes Made Up 06",
    # What the list reads.
    "id": "Identifier Of The Login Made Up 07", "host": "Long-Site-Of-The-Login-08.Example", "username": "Username Of The Login Is Made Up 09", "label": "Label Of The Login Is It Made Up 10",
    "detail": "Second.Factor.Goes.To@Nowhere.Example11", "note.title": "Title Of The Secret Note Made Up 12", "note.text": "Text Of The Secret Note Is Made Up 13", "note.folder": "Folder Of The Note Is It Made Up 14",
    "file.label": "Label Of The File Is That Made Up 15", "file.name": "Name Of The File Is That Made Up 16", "file.folder": "Folder Of The File Is It Made Up 17", "card.holder": "Holder Of The Card Is One Made Up 18", "query": "The Search That Is Typed Made Up 19",
}
T = TEXTS


def entry(id, host="", user="", password="", notes="", file=None, totp=None, passkey=None, old=(), item=None, second=None, label=""):
    f = s(id) + s(host) + s(user) + s(password) + s(notes) + b"\0" + pack("<QQ", 1, 1) + b"\0"
    f += b"\1" + b"".join(map(s, (file[0], file[1], "a/b"))) + pack("<Q", 1) + s("00") + s(file[2]) + s(file[3]) if file else b"\0"
    f += b"\1" + s(totp) + s("") + s("") + b"\6" + pack("<I", 30) + b"\0\0\0\0" if totp else b"\0"
    f += b"\1" + s(host) + s("c") + s("") + s("u") + s("u") + s(passkey) + pack("<Q", 1) if passkey else b"\0"
    f += b"\0" + pack("<I", len(old)) + b"".join(s(p) + pack("<Q", 1) for p in old)
    f += b"\1" + s(item[0]) + s(item[1]) + pack("<I", len(item[2])) + b"".join(s(k) + s(v) for k, v in sorted(item[2].items())) + s(item[3]) if item else b"\0"
    f += b"\0\0" + pack("<Q", 0)
    f += b"\1" + s("email") + s(second) if second else b"\0"
    return f + b"\0" + pack("<I", 0) + s("") + s(label) + pack("<I", 0) + b"\0"


ALL = [
    entry(T["id"], T["host"], T["username"], T["password"], T["login.notes"], totp=T["code"], old=[T["old"]], second=T["detail"], label=T["label"]),
    entry("2", T["host"], T["username"], passkey=T["passkey"]),
    entry("3", notes=T["note.text"], item=("note", T["note.title"], {}, T["note.folder"])),
    entry("4", item=("card", "", {"number": T["card.number"], "cvv": "1234", "holder": T["card.holder"]}, "")),
    entry("5", item=("wifi", "", {"ssid": "n", "password": T["wifi.secret"]}, "")),
    entry("6", file=(T["file.label"], T["file.name"], T["file.key"], T["file.folder"])),
]
frame = pack("<I", len(ALL)) + b"".join(ALL)
plain("entries", frame)
# One that stops in the last entry, after everything in it was read.
plain("cut", frame[:-1])
plain("words", pack("<I", 1) + s("Card") + s("Tarjeta"))
plain("password", T["password"].encode())
plain("host", T["host"].encode())
plain("folder", T["file.folder"].encode())
for i, q in enumerate((T["query"], T["query"] + "x", T["username"], T["note.text"], "", "")):
    plain(f"ask{i}", s(q) + bytes([4 if i == 5 else 3 if i == 3 else 0, 8, 0, 0]) + pack("<I", 1) + s(T["id"]) + pack("<Q", 7))
plain("query", T["query"].encode())
# Private, but no secret, and not wiped by the entry's port: looked for till the last but one line.
NAMES = ("id", "host", "username", "label", "detail", "file.label", "file.name", "file.folder")
for name, t in TEXTS.items():
    b = t.encode()
    if name in NAMES: name = "names." + name
    assert len(b) >= 32, name
    # The start is what a short copy has; the allocator writes over it in a freed block, so the end too.
    for how, x in (("", b), ("folded", t.lower().encode())):
        if how and x == b: continue
        plain(f"{name},{how}", x[:16]); plain(f"{name},{how}.end", x[-16:])

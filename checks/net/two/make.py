"""make.py VULTI_UI NEW_FOLDER: a TEST vault on two devices, made here and now, for half.py: NEW_FOLDER/a and /b, a folder for each device with the picture that
opens it (picture.png) and what the browser's door is asked (*.json). Throwaway: made up names, one login, nothing of anybody's. The two are paired over a folder,
or with VULTI_NET over that network, and then each knows where the other is to be found."""
import json, os, pathlib, shutil, subprocess, sys
ui, new = os.path.abspath(sys.argv[1]), pathlib.Path(sys.argv[2]).absolute(); new.mkdir(); here = pathlib.Path(__file__).resolve().parent
work = new / "work"; x = work / "x"; x.mkdir(parents=True); V = "blood test one"
def walk(who, name, script):
    f = work / f"{name}.txt"; f.write_text(script); log = open(work / f"{name}.log", "wb")
    p = subprocess.Popen(["timeout", "200", ui, "walk", str(work / who), str(f)], stdout=log, stderr=subprocess.STDOUT, env={**os.environ, "VULTI_NAME": f"Mac {who.upper()}", "VULTI_XFER": str(x), "VULTI_LINK": str(work / "link")}); p.name = name; return p
def end(*ps):
    for p in ps:
        p.wait(); said = (work / f"{p.name}.log").read_text(errors="replace"); wrong = [l for l in said.splitlines() if l.startswith("FAIL") or "trap" in l]
        if wrong or p.returncode: sys.exit(f"make: FAILED at {p.name}, exit {p.returncode}: {wrong[:4] or said[-300:]}")
for who in "ab": (work / who).mkdir()
(work / "link").mkdir()
(x / "code.json").write_text(json.dumps({"type": "add-code", "host": "www.amber.example", "username": "ada@mail.example", "text": "otpauth://totp/amber.example:ada?secret=JBSWY3DPEHPK3PXPJBSWY3DPEHPK3PXP&issuer=amber.example"}))
(x / "query.json").write_text(json.dumps({"type": "query", "host": "www.amber.example"}))
(x / "used.json").write_text(json.dumps({"type": "used", "host": "www.amber.example", "username": "ada@mail.example"}))
# A vault of two devices with its emergency picture, as blood/ui_app/scripts/picture has it, but that the vault has one login in the end. The picture opens the
# vault on either device by itself: so the two may be opened on two machines with nothing passed between them.
end(walk("a", "1-host", f"""wait\tlocked\t8
press\tAdd vault
press\tThis computer, a phone
press\tContinue
type\tVault name\t{V}
type\tVault name again\t{V}
press\tCreate vault
wait\tshowqr\t10
savekey\t/x/pic.png
wait\temergencyformtrue\t60
expect\tMake an emergency key\t5
press\tMake key
wait\tpicturemadeon,emergencypicture\t5
expect\tMade on Mac B\t100
expect\tCheck key\t20
savekey\t/x/picture.png
press\tCheck key
drop\t/x/picture.png
wait\tfinished\t30
expect\tYour vault is ready\t5
press\tDone
wait\tunlocked\t5
nav\tadd
sleep\t0.8
type\t#0\twww.amber.example
type\t#1\tada@mail.example
type\t#2\tTest-1!amber
press\tSave
waitentries\t1\t8
browser\t/x/code.json
sleep\t6
lock
wait\tlocked\t5
sleep\t1
end
"""), walk("b", "1-guest", """wait\tlocked\t8
waitfile\t/x/pic.png\t30
drop\t/x/pic.png
wait\temergencyformtrue\t60
press\tMake key
wait\temergencypicture\t5
press\tCoast picture 2
expect\tWaiting for every device to get this picture\t100
expect\tCheck key\t60
expect\tChecked on Mac A\t60
press\tDone
wait\tunlocked\t5
waitentries\t1\t60
sleep\t5
lock
wait\tlocked\t5
sleep\t1
end
"""))
for who in "ab":
    shutil.move(str(work / who), str(new / who))
    for p in (new / who).glob("*.png"): p.unlink()
    k = new / who / "kit"; k.mkdir(); shutil.copy(x / "picture.png", k)
    shutil.copy(x / "code.json", k)
    shutil.copy(x / "query.json", k)
    shutil.copy(x / "used.json", k)
shutil.rmtree(work); print("make: ok: two devices of one test vault")

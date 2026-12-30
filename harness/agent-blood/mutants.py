#!/usr/bin/env python3
"""mutants.py DIR: takes one rule at a time out of a copy of blood/helpers/agent
in DIR and runs its tests. Each must make the test named with it fail."""
import os, re, shutil, subprocess, sys

here = os.path.dirname(os.path.abspath(__file__))
src = os.path.join(here, "../../blood/helpers/agent")
work = os.path.join(os.path.abspath(sys.argv[1]), "mutants")

M = [
    ("a new site needs no yes", "desk.blood", "{ has(a.sites, site) || has(a.confirmed, site) }", "{ true }",
     "a password goes to a new site only once the user says yes in the app"),
    ("no answer is a yes", "desk_access.blood", "if answer == .Some(true) { put(", "if answer != .Some(false) { put(",
     "a password goes to a new site only once the user says yes in the app"),
    ("a no is asked again", "desk_access.blood", "if answer == .Some(false) { put(mut d.grant.logins[i].refused, c.h.get(site)) }", "",
     "a password goes to a new site only once the user says yes in the app"),
    ("a page of any site", "desk_rotation.blood", "if !on_site || !may { continue }", "", "after a yes the password goes there, and only there"),
    ("where a login was is forgotten", "desk_access.blood", "if index_of(d.moved, id) is .Some(i) {", "if index_of([], id) is .Some(i) {",
     "a new access is no yes to a site the agent moved a login to"),
    ("a new access keeps the rotations", "desk_access.blood", "if same_unlock && index_of(logins, r.login).is_some() {", "if same_unlock {",
     "a new access ends what the last one had begun for other logins"),
    ("a new access leaves their saves", "desk_access.blood", "if r.open() && !r.site_may_have_it() { away.push(r.record.clone()) }", "",
     "a new access ends what the last one had begun for other logins"),
    ("a save for any login", "desk_rotation.blood", "if d.allowed(c.h.get(m)).is_none() { return .None }", "if d.allowed(c.h.get(m)).is_none() { return .Some(m) }",
     "a pending save is settled only for a login the user allowed"),
    ("a save for what a login looks like", "desk_rotation.blood", "if as_it_was || as_known { .Some(login) } else { .None }", ".Some(login)",
     "a login made to look like another one does not get its pending save"),
    ("only a report counts", "desk.blood", "r.change_filled || r.unreported > 0", "r.change_filled", "a new password a page got is not dropped without word of it"),
    ("an end drops what a page got", "desk.blood", "r.change_filled || r.unreported > 0", "false", "nor when the access ends, a new one begins or the time runs out"),
    ("an end leaves every save", "desk_access.blood", "    let away = d.drop_unfilled(NEVER)\n    d.no_grant()", "    let away: Vec<str> = []\n    d.no_grant()",
     "one that no page got is thrown away when the access ends"),
    ("a start goes on after its access", "desk_rotation.blood", "if d.number() != c.number || !d.given || after.session != c.vault.session || d.allowed(login).is_none() || d.holds(login) {", "if false {",
     "a start whose access ended meanwhile begins nothing"),
    ("a start goes on in another access", "desk_rotation.blood", "if d.number() != c.number || !d.given", "if !d.given",
     "a start whose access ended meanwhile begins nothing"),
    ("what is answered is allowed", "desk_access.blood", "for r in rows { put_allowed(mut logins, d.allow(mut c, v, r.e)) }",
     "for t in got.all[1..] { put_allowed(mut logins, Allowed { id: c.own(t), site: \"\", username: \"\", sites: [], confirmed: [], refused: [] }) }",
     "access is for logins that were offered, whatever is answered"),
    ("every login is allowed", "desk_access.blood", "if c.among(got.all[1..], r.e.id) { rows.push(r) }", "rows.push(r)", "access is for logins that were offered, whatever is answered"),
    ("two questions at once", "desk_access.blood", "if d.asking { fail c.no(NOT_GIVEN) }", "", "one question at a time"),
    ("a lock changes nothing for a question", "desk_access.blood", "if after.session != v.session { fail c.no(LOCKED) }", "", "a question answered after a lock gives nothing"),
    ("the access never runs out", "desk_access.blood", "if c.now >= d.grant.until {", "if false {", "the access and an arm run out"),
    ("an arm never runs out", "desk.blood", "r.armed_until > now", "true", "the access and an arm run out"),
]

env = dict(os.environ, PATH=os.environ["PATH"] + ":" + os.path.expanduser("~/.blood/bin"), BLOOD_TOOLCHAIN_AUTO="0", BLOOD_OFFLINE="1", MACOSX_DEPLOYMENT_TARGET="14.0")


def run(name, file, old, new):
    at = os.path.join(work, "agent")
    shutil.rmtree(at, ignore_errors=True)
    shutil.copytree(src, at, ignore=shutil.ignore_patterns(".blood"))
    open(os.path.join(work, "workspace.blood"), "w").write('Workspace { members: ["agent"] }\n')
    if file:
        p = os.path.join(at, file)
        s = open(p).read()
        assert s.count(old) == 1, f"{name}: {s.count(old)} places"
        open(p, "w").write(s.replace(old, new))
    r = subprocess.run(["blood", "test", "--release", "agent"], cwd=work, env=env, capture_output=True, text=True)
    return r.stdout + r.stderr


bad = 0
out = run("as it is", None, None, None)
print("as it is:", out.strip().splitlines()[-1])
bad += "failed=0" not in out
for name, file, old, new, test in M:
    out = run(name, file, old, new)
    last = out.strip().splitlines()[-1]
    ran = re.search(r"passed=\d+ failed=[1-9]", out)
    ok = bool(ran) and test in out
    bad += not ok
    print(("caught  " if ok else "MISSED  ") + f"{name}: {test}" + ("" if ok else "\n" + out[-1500:]))
print("missed:", bad)
sys.exit(bool(bad))

#!/usr/bin/env python3
"""Deliberately broken copies of blood/net/tls/hybrid.blood and of what the patch adds elsewhere, each of which hybrid_tests.blood, or secure's tests, must catch:
broken.py SCRATCH [NUMBER ...]"""
import os, pathlib, shutil, subprocess, sys

HERE = pathlib.Path(__file__).resolve().parent
H, W, S, C = "hybrid.blood", "handshake/wire.blood", "handshake.blood", "../secure/channel.blood"
COPIES = [
    (H, "fresh[0..32], fresh[32..64]", "fresh[0..32], fresh[0..32]", "one seed for both"),
    (H, "fresh[0..32], fresh[32..64]", "fresh[32..64], fresh[0..32]", "the seeds the wrong way round"),
    (H, "            p.fresh = fresh\n", "", "ML-KEM's random bytes not taken: its key is everybody's"),
    (C, "random[32..96]", "random[0..64]", "the handshake's seed used again for ML-KEM"),
    (C, ".Open { session } => session.export(label, context, mut out), _ => false", ".Open { session } | .Judging { session, .. } => session.export(label, context, mut out), _ => false", "a login made before the relay is trusted"),
    ("handshake/server.blood", "    exporter_master(schedule, transcript, mut exporter)\n", "", "the two ends export something else"),
    (H, "    out.push_bytes(ek)\n    hs_push_share(scalar, Group.X25519, mut out)\n    push_be16", "    hs_push_share(scalar, Group.X25519, mut out)\n    out.push_bytes(ek)\n    push_be16", "the halves of the share the wrong way round"),
    (H, "mut both[0..32])?; true", "mut both[32..64])?; true", "ML-KEM's secret in X25519's place"),
    (H, "    let _ = std.slice.copy_bytes(mut both[32..64], other.bytes)\n", "", "X25519's secret left out"),
    (H, "if answer.len != HYBRID_ANSWER {", "if answer.len < HYBRID_ANSWER {", "an answer too long"),
    (H, "{ 4 + 32 } else { 0 }", "{ 0 } else { 0 }", "the second share not counted"),
    (W, " || (st.group is .X25519Mlkem768 && asked is .X25519) {", " {", "asked again for a share it has"),
    (W, "    if st.group is .X25519Mlkem768 && code == Group.X25519.code() { st.group = Group.X25519 }\n", "", "the second share not taken"),
    (S, "    if plan.cfg.hybrid { push_be16(mut out, Group.X25519Mlkem768.code()) }\n", "    push_be16(mut out, Group.X25519Mlkem768.code())\n", "offered though not asked for"),
    (S, "    if plan.cfg.hybrid { push_be16(mut out, Group.X25519Mlkem768.code()) }\n", "    if group is .X25519Mlkem768 { push_be16(mut out, group.code()) }\n", "other groups in the second hello"),
]
scratch = pathlib.Path(sys.argv[1]).resolve()
only = [int(x) for x in sys.argv[2:]] or range(len(COPIES))
ok = 0
for i in only:
    file, old, new, why = COPIES[i]
    d = scratch / f"b{i}"
    shutil.rmtree(d, ignore_errors=True)
    (d / "ws").mkdir(parents=True)
    subprocess.run([HERE / "../tailcat/stage.sh", d / "ws"], check=True)
    f = d / "ws/blood/net/tls" / file
    s = f.read_text()
    assert s.count(old) == 1, (i, why, s.count(old))
    f.write_text(s.replace(old, new))
    r = subprocess.run(["blood", "--db", str(d / "db"), "test", "--release", *(["blood/net/secure"] if file == C or file.endswith("server.blood") else ["blood/net/tls"])], cwd=d / "ws", env=dict(os.environ, BLOOD_CACHE_DIR=str(d / "cache")), capture_output=True, text=True, timeout=120)
    last = [l for l in (r.stdout + r.stderr).splitlines() if "failed=" in l][-1:]
    caught = bool(last) and r.returncode != 0 and "refused=0" in last[0] and "failed=0" not in last[0]
    shutil.rmtree(d)
    ok += caught
    print(f"{'caught' if caught else 'NOT CAUGHT'}  {i:2} {why}: {last[0] if last else (r.stdout + r.stderr)[-300:]}", flush=True)
print(f"{ok} of {len(only)} caught")
sys.exit(ok != len(only))

#!/usr/bin/env python3
"""The C interface of vulti's crates/vulti-net held against its own Rust functions, on this machine alone:
    check.py CHECKOUT_OF_VULTI SCRATCH [--broken [NUMBER ...]]

Two devices, each a process: peer.c on the header, or peer.rs on the Rust functions. All four pairs, through the relay alone and with
direct paths, in a network namespace that has loopback and nothing else (needs root). Every pair must print the same lines.
--broken: copies of the crate with one fault each, each of which must be caught; 0 is an unbroken copy, which must not.

A TEST COPY of the crate is built, with ONE line changed: the relay is VN_TEST_RELAY's (relay.py) and not iroh's public ones. It is built
without link-time optimisation, which is what makes it quick; build.sh's library is the unchanged crate. Linux; no downloads."""
import concurrent.futures as cf, os, pathlib, shutil, subprocess, sys, time

HERE = pathlib.Path(__file__).resolve().parent
ALONE = HERE.parents[2] / "checks/net/tailcat-peer/loopback.sh"
RELAY = ("lib.rs", ".relay_mode(RelayMode::Default)",
         '.relay_mode(RelayMode::custom([std::env::var("VN_TEST_RELAY").expect("VN_TEST_RELAY").parse::<RelayUrl>().expect("VN_TEST_RELAY")]))')
BROKEN = [
    ("lib.rs", "", "", "not broken"),
    ("lib.rs", "send.write_all(&[PREAMBLE]).await.map_err(err(\"preamble\"))?;", "", "the first byte not sent"),
    ("lib.rs", "recv.read_exact(&mut first).await.ok()?;", "first[0] = PREAMBLE;", "the first byte handed on to the app"),
    ("lib.rs", "if conn.alpn() == ALPN_QR { qr } else { sync }", "if conn.alpn() == ALPN_QR { sync } else { qr }", "QR and sync mixed up"),
    ("lib.rs", "let (qr_tx, qr_rx) = mpsc::channel(16);", "let (qr_tx, qr_rx) = mpsc::channel(17);", "one more waits than may"),
    ("lib.rs", "if options.relay_only {", "if false {", "relay_only not kept to"),
    ("lib.rs", "let _ = timeout(Duration::from_secs(5), send.stopped()).await;", "", "close_write does not wait for the other side"),
    ("lib.rs", "Some(c) => c.0.notified().await,", "Some(_) => std::future::pending().await,", "a cancel ignored"),
    ("lib.rs", "self.0.notify_one();", "self.0.notify_waiters();", "a cancel before the dial lost"),
    ("lib.rs", 'format!("{ADDRESS_PREFIX}{},{relay}", self.ep.id())', 'format!("{ADDRESS_PREFIX}{};{relay}", self.ep.id())', "the address written another way"),
    ("ffi.rs", "Err(e) if e == TIMED_OUT => -2,", "Err(e) if e == TIMED_OUT => -1,", "no time told from an error"),
    ("ffi.rs", "Ok(n) => n as isize,", "Ok(0) => -1,\n        Ok(n) => n as isize,", "the end told as an error"),
    ("ffi.rs", "(*conn).write(slice::from_raw_parts(data, len)).is_ok()", "(*conn).write(slice::from_raw_parts(data, len.min(65536))).is_ok()", "a long write cut short"),
    ("ffi.rs", "Node::start(&key, Options { relay_only })", "Node::start(&crate::key_generate(), Options { relay_only })", "the key not used"),
    ("ffi.rs", "guard((), || (*conn).close())", "guard((), || ())", "a close that does nothing"),
    ("ffi.rs", "guard(true, || (*node).is_closed())", "guard(true, || false)", "a closed node said to be open"),
]
INSIDE = sys.argv[1] == "--inside"
crate, scratch = pathlib.Path(sys.argv[1]).resolve() / "crates/vulti-net", pathlib.Path(sys.argv[2]).resolve()
broken = "--broken" in sys.argv
only = broken and [int(x) for x in sys.argv[4:]] or range(len(BROKEN))
copy = scratch / "vulti-net"
if not INSIDE:
    scratch.mkdir(parents=True, exist_ok=True)
env = dict(os.environ, CARGO_TARGET_DIR=str(scratch / "target"), CARGO_PROFILE_RELEASE_LTO="off", CARGO_PROFILE_RELEASE_STRIP="false")


def change(file, old, new):
    f = copy / "src" / file
    s = f.read_text()
    assert s.count(old) == 1, (old, s.count(old))
    f.write_text(s.replace(old, new))


def stage(*edits):
    shutil.rmtree(copy, ignore_errors=True)
    shutil.copytree(crate, copy, ignore=shutil.ignore_patterns("target"))
    shutil.copy(HERE / "peer.rs", copy / "examples/peer.rs")
    for e in (RELAY, *edits):
        change(*e)


def build(what, *args):
    subprocess.run(["cargo", "build", "-q", "--release", "--locked", "--offline", "--manifest-path", copy / "Cargo.toml", *args], env=env, check=True)
    if args == ("--lib",):
        subprocess.run([os.environ.get("CC", "cc"), "-Wall", "-Wextra", "-Werror", "-O1", "-I", copy / "include", HERE / "peer.c",
                        scratch / "target/release/libvulti_net.a", "-pthread", "-ldl", "-lm", "-o", what], check=True)
    else:
        shutil.copy(scratch / "target/release/examples/peer", what)


def inside(host, guest, d, mode):
    """In the namespace: the relay, the two devices, what they printed."""
    relay = subprocess.Popen([sys.executable, "-I", HERE / "relay.py", d / "port"], stdout=open(d / "relay.txt", "w"))
    while not (d / "port").exists():
        assert relay.poll() is None
    e = dict(os.environ, VN_TEST_RELAY=f"http://127.0.0.1:{(d / 'port').read_text()}/")
    p = [subprocess.Popen(["timeout", "45", x, r, d, mode], env=e, stdout=open(d / f"{r}.txt", "w"), stderr=open(d / f"{r}.err", "w"))
         for x, r in ((host, "host"), (guest, "guest"))]
    # When one ends with an error the other has nobody to wait for.
    while any(x.poll() is None for x in p) and not any(x.poll() for x in p):
        time.sleep(0.05)
    time.sleep(1 if any(x.poll() is None for x in p) else 0)
    for x in p:
        x.terminate()
    code = [x.wait() for x in p]
    relay.terminate()
    relay.wait()
    sys.exit(any(code))


def pair(host, guest, name, mode):
    d = scratch / "runs" / name
    shutil.rmtree(d, ignore_errors=True)
    d.mkdir(parents=True)
    r = subprocess.run(["sh", ALONE, sys.executable, __file__, "--inside", host, guest, d, mode], capture_output=True, text=True)
    assert (d / "relay.txt").exists(), r.stderr
    said = {x: (d / f"{x}.txt").read_text(errors="replace").splitlines() for x in ("host", "guest")}
    return r.returncode, said, (d / "relay.txt").read_text().strip()


def first(a, b):
    """The first line in which two devices' lines differ."""
    for r in ("host", "guest"):
        for i in range(max(len(a[r]), len(b[r]))):
            x, y = (s[r][i] if i < len(s[r]) else "nothing" for s in (a, b))
            if x != y:
                return f"{r}: \"{y}\" for \"{x}\""


def main():
    stage()
    build(scratch / "rust", "--example", "peer")
    build(scratch / "c", "--lib")
    peers = {"rust": scratch / "rust", "c": scratch / "c"}
    if not broken:
        jobs = [(h, g, m) for m in ("relay", "any") for h in peers for g in peers]
        with cf.ThreadPoolExecutor(4) as pool:
            got = list(pool.map(lambda j: pair(peers[j[0]], peers[j[1]], "-".join(j), j[2]), jobs))
        bad = 0
        for (h, g, m), (code, said, relay) in zip(jobs, got):
            want = got[0 if m == "relay" else 4][1]
            wrong = first(want, said) or (code and "a device ended with an error") or ""
            # What both print must also be right, not only the same.
            must = [(r, l) for r, l in MUST if l not in said[r]] + [(r, x) for r in said for x in [f"direct: {'no' if m == 'relay' else 'yes'}"] if x not in said[r]]
            bad += bool(wrong or must)
            print(f"{'DIFFERS' if wrong or must else 'same'}  host {h}, guest {g}, {m}: {len(said['host'])} + {len(said['guest'])} lines; {relay} {wrong} {must or ''}")
        print(f"{len(jobs) - bad} of {len(jobs)} as they should")
        return bool(bad)
    code, want, _ = pair(peers["rust"], peers["rust"], "good", "relay")
    assert code == 0
    built, runs, pool = [], {}, cf.ThreadPoolExecutor(3)
    for i in only:
        file, old, new, why = BROKEN[i]
        stage(*([(file, old, new)] if old else []))
        build(scratch / f"b{i}", "--lib")
        built.append(i)
        b, c = scratch / f"b{i}", peers["c"]
        for r, two in (("host", (b, c)), ("guest", (c, b)), ("both", (b, b))):
            # Both only where one is not enough: no direct path forms while the other device has none.
            if r != "both" or i in (0, 5):
                runs[i, r] = pool.submit(pair, *two, f"b{i}-{r}", "relay")
    good = 0
    for i in built:
        notes = [(r, first(want, runs[i, r].result()[1]) or ("ended with an error" if runs[i, r].result()[0] else None)) for r in ("host", "guest", "both") if (i, r) in runs]
        notes = [f"as {r}, {n}" for r, n in notes if n]
        good += bool(notes) == bool(i)
        print(f"{('NOT CAUGHT', 'caught')[bool(notes)] if i else ('as it should', 'CAUGHT')[bool(notes)]}  {i:2} {BROKEN[i][3]}: {notes[0] if notes else ''}")
    print(f"{good} of {len(built)} as they should")
    return good != len(built)


# Read from vulti-net's source, not from a run.
MUST = [("host", "waiting for nobody: 16 kept"), ("guest", "read, to the end: 500000 bytes, right yes, last 0"), ("guest", "read, nothing comes: -2"),
        ("guest", "read, closed here meanwhile: -1"), ("host", "read, the guest closed: -1"), ("host", "read, after the end: 0"),
        ("guest", "read, QR: 3000000 bytes, right yes, last 1"), ("host", "read, QR: 3000000 bytes, right yes, last 1"),
        ("guest", "dial, cancelled before: no [dial: cancelled]"), ("guest", "dial, cancelled meanwhile: no [dial: cancelled]"),
        ("guest", "dial, nobody has this key: no [dial: timed out]"), ("host", "end"), ("guest", "end")]
if INSIDE:
    inside(sys.argv[2], sys.argv[3], pathlib.Path(sys.argv[4]), sys.argv[5])
sys.exit(main())

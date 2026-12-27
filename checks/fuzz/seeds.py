#!/usr/bin/env python3
"""The first corpus, from the traffic of mac/differential's cases.

  seeds.py CASES CORPUS     CASES: files that vb-mac-cases wrote; CORPUS: a folder, one folder in it for each target
"""
import hashlib, os, struct, sys
MOST, LONGEST = 1500, 1 << 16
def two(*parts):  # as `Cut` reads them: two bytes of length before each but the last
    return b"".join(struct.pack(">H", len(p)) + p for p in parts[:-1]) + parts[-1]
TEXT = {"parse_otpauth": "otp", "totp_from_secret": "otp", "totp_fixed_value": "otp", "parse_code_transfer": "transfer", "wifi_from_qr": "wifi", "id_from_barcode": "barcode",
        "read_offer": "pairtext", "split_qr": "pairtext", "qr_link": "pairtext", "change_password_url": "text", "folder_path": "text", "normalize_vault_name": "text",
        "is_emergency_key": "text", "ssh_key_blob": "text"}
def lines(frame):
    n, at, out = struct.unpack_from("<I", frame)[0], 4, []
    for _ in range(n):
        k = struct.unpack_from("<I", frame, at)[0]; out.append(frame[at + 4:at + 4 + k]); at += 4 + k
    return out
def of(name, a):
    if name in TEXT: yield TEXT[name], a[0]
    elif name == "id_from_printed_text":
        try: yield "printed", b"\n".join(lines(a[0]) + lines(a[1]))
        except struct.error: pass
    elif name == "id_from_text": yield "zone", b"\n".join(lines(a[0]))
    elif name == "site_clean": yield "site", two(b"bank.com", a[0])
    elif name == "normalize_login_url": yield "site", two(a[1], a[0])
    elif name == "parse_code_export": yield "codefile", a[0]
    elif name == "plan_password_import": yield "csv", a[0]
    elif name == "backup_header_length": yield "backuphead", a[0]
    elif name == "vault_from_bytes": yield "vault", a[0]
    elif name == "key_share_from_bytes": yield "share", a[0]
    elif name == "vault_log_from_bytes": yield "log", a[0]
    elif name == "quick_store_from_bytes": yield "quick", a[0]
    elif name == "activity_box_from_bytes": yield "activitybox", a[0]
    elif name == "hidden_picture_from_bytes": yield "hidden", a[0]
    elif name in ("ssh_agent_request", "ssh_agent_body_length", "ssh_device_signature", "ssh_fingerprint"): yield "ssh", a[0]
    elif name == "ssh_describe": yield "ssh", two(a[1], a[0])
    elif name in ("unpack_sync", "vault_log_apply", "sketch_fingerprint", "vault_log_delta_for", "vault_log_delta_parts_for_sketch"): yield "sync", b"\1\1" + a[0]
    elif name == "unlocked_vault_open_backup": yield "backup", a[0]
    elif name == "session_initiator_finish_begin": yield "handshake", b"\0" + a[0]
    elif name == "session_responder_new_begin": yield "handshake", b"\1" + a[0]
def main(cases, corpus):
    kept = {}
    for f in sorted(os.listdir(cases)):
        b, at = open(os.path.join(cases, f), "rb").read(), 0
        while at + 4 <= len(b):
            n = struct.unpack_from("<I", b, at)[0]
            if not n or at + 4 + n > len(b): break
            p = at + 4; at += 4 + n
            l = b[p] & 127; name = b[p + 1:p + 1 + l].decode(); p += 1 + l
            a, k = [], b[p]; p += 1
            for _ in range(k):
                m = struct.unpack_from("<I", b, p)[0]; a.append(b[p + 4:p + 4 + m]); p += 4 + m
            for target, seed in of(name, a):
                all = kept.setdefault((target, name), {})
                if len(seed) <= LONGEST and len(all) < MOST: all[hashlib.sha1(seed).hexdigest()[:16]] = seed
    count = {}
    for (target, name), all in kept.items():
        os.makedirs(os.path.join(corpus, target), exist_ok=True)
        for h, seed in all.items(): open(os.path.join(corpus, target, "seed-" + h), "wb").write(seed)
        count[target] = count.get(target, 0) + len(all)
    print(" ".join(f"{t}:{n}" for t, n in sorted(count.items())))
main(*sys.argv[1:])

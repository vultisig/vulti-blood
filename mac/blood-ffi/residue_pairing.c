/* What the library leaves of a handshake, its session and what is sealed to a
 * device's key in memory (residue_look.h).
 *
 *   residue_pairing <file of residue_pairing.py>
 *
 * Its random bytes are those the case program drew for the same handshake. */
#define getentropy look_getentropy
#include "residue_look.h"
#undef getentropy

static const uint8_t *drawn; static size_t drawn_n;
int getentropy(void *to, size_t n) {
    if (n > drawn_n) { puts("too much drawn"); exit(1); }
    for (size_t i = 0; i < n; i++) ((uint8_t *)to)[i] = drawn[i] ^ MASK;
    drawn += n; drawn_n -= n; return 0;
}
/* What is drawn next: the blob stays under its mask till it is asked for. */
static void draw(const char *name) {
    if (drawn_n) { puts("not all was drawn"); exit(1); }
    for (int i = 0; i < blob_count; i++) if (!strcmp(blobs[i].name, name)) { drawn = blobs[i].p; drawn_n = blobs[i].n; return; }
    exit(2);
}
static uint8_t kept[8][8192]; static size_t kept_n[8];
/* An answer that is not secret, from `at` on. */
static void keep(int k, int32_t n, int at) { good(n); kept_n[k] = n - at; memcpy(kept[k], out + at, n - at); done(); }
static uint64_t begun(int32_t n) { return made(n); }
static uint64_t initiator(void) { draw("draws_new"); In p = in("purpose"), k = in("key_a"); return made(vb_mac_session_initiator_new(A(p), A(k), out, ROOM)); }
/* `finish` up to where the device signs. */
static uint64_t to_sign(uint64_t i) {
    In p = in("peers"); uint64_t f = begun(vb_mac_session_initiator_finish_begin(i, kept[1], kept_n[1], A(p), out, ROOM));
    draw("draws_a"); In s = in("seed_a"); good(vb_mac_session_initiator_finish_sign(f, A(s), out, ROOM)); done(); return f;
}

int main(int argc, char **argv) {
    begin(argc, argv);
    in("password"); in("seed_a");
    if (!look("control: a password and a seed are there")) return 1;
    done();

    /* The handshake, both ends. */
    uint64_t i = initiator(); look("SessionInitiator.init");
    static uint8_t qr[512]; int32_t n = vb_mac_session_initiator_qr(i, out, ROOM); if (n < 200) return 1;
    size_t qr_n = n - 4; for (size_t j = 0; j < qr_n; j++) qr[j] = out[4 + j] ^ MASK;
    done(); look("qr");
#define QR ({ for (size_t j = 0; j < qr_n; j++) out[ROOM - 512 + j] = qr[j] ^ MASK; out + ROOM - 512; }), qr_n
    n = vb_mac_read_offer(QR, out, ROOM - 512); good(n); done(); look("readOffer");
    n = vb_mac_qr_link(QR, out, ROOM - 512); if (n < 200) return 1; done(); look("qrLink");
    n = vb_mac_qr_with_vault(QR, (const uint8_t *)"main", 4, out, ROOM - 512); good(n);
    { size_t m = n - 5; memmove(out + ROOM - 1024, out + 5, m); wipe(out, 1024); n = vb_mac_split_qr(out + ROOM - 1024, m, out, ROOM - 1024); good(n); }
    done(); look("qrWithVault, splitQr");
    In p = in("peers_b"); uint64_t a = begun(vb_mac_session_responder_new_begin(QR, A(p), out, ROOM - 512)); look("SessionResponder.init: the QR read");
    draw("draws_b"); In k = in("key_b"), s = in("seed_b"); good(vb_mac_session_responder_new_sign(a, A(k), A(s), out, ROOM)); done(); look("the same: to be signed");
    s = in("sig_b"); uint64_t r = begun(vb_mac_session_responder_new_end(a, A(s), out, ROOM)); end(a); look("the same: signed");
    n = vb_mac_session_responder_response(r, out, ROOM); if (n < 6000) return 1; kept_n[1] = n - 4; memcpy(kept[1], out + 4, n - 4); done();
    p = in("peers"); uint64_t f = begun(vb_mac_session_initiator_finish_begin(i, kept[1], kept_n[1], A(p), out, ROOM)); look("SessionInitiator.finish: the response believed");
    draw("draws_a"); s = in("seed_a"); good(vb_mac_session_initiator_finish_sign(f, A(s), out, ROOM)); done(); look("the same: to be signed");
    s = in("sig_a"); good(n = vb_mac_session_initiator_finish_end(f, A(s), out, ROOM)); uint64_t one; memcpy(&one, out + 1, 8); kept_n[2] = n - 13; memcpy(kept[2], out + 13, n - 13); done(); end(f); look("the same: signed");
    uint64_t two = begun(vb_mac_session_responder_complete(r, kept[2], kept_n[2], out, ROOM)); look("SessionResponder.complete");
    end(i); end(r); look("the two sessions alone");
    s = in("message"); keep(3, vb_mac_secure_session_seal(one, A(s), out, ROOM), 5); look("seal");
    kept[3][3] ^= 1; n = vb_mac_secure_session_open(two, kept[3], kept_n[3], out, ROOM); refused(n); look("open refused"); kept[3][3] ^= 1;
    good(vb_mac_secure_session_open(two, kept[3], kept_n[3], out, ROOM)); done(); look("open");
    n = vb_mac_secure_session_peer_identity(two, out, ROOM); done();
    end(one); end(two); look("all ended");

    /* Where it stops: each uses up what the Rust does. */
    i = initiator(); kept[1][3300] ^= 1; p = in("peers"); refused(vb_mac_session_initiator_finish_begin(i, kept[1], kept_n[1], A(p), out, ROOM)); kept[1][3300] ^= 1; look("finish refused: a wrong tag; the QR's text stays"); end(i); look("all ended: after that");
    i = initiator(); p = in("peers"); f = begun(vb_mac_session_initiator_finish_begin(i, kept[1], kept_n[1], A(p), out, ROOM)); end(i); look("finish, the initiator ended"); end(f); look("all ended: the seed refused");
    i = initiator(); p = in("peers"); f = begun(vb_mac_session_initiator_finish_begin(i, kept[1], kept_n[1], A(p), out, ROOM)); end(i); refused(vb_mac_session_initiator_finish_sign(f, out, 5, out + 64, ROOM - 64)); look("all ended but a used step: a seed that is none"); end(f);
    i = initiator(); f = to_sign(i); end(i); look("finish: to be signed, the initiator ended"); end(f); look("all ended: the device does not sign");
    p = in("peers_b"); a = begun(vb_mac_session_responder_new_begin(QR, A(p), out, ROOM - 512)); end(a); look("all ended: init, a key refuses");
    for (int late = 0; late < 2; late++) {
        p = in("peers_b"); a = begun(vb_mac_session_responder_new_begin(QR, A(p), out, ROOM - 512)); draw("draws_b"); k = in("key_b"); s = in("seed_b"); good(vb_mac_session_responder_new_sign(a, A(k), A(s), out, ROOM)); done();
        if (!late) { end(a); look("all ended: init, the device does not sign"); continue; }
        s = in("sig_b"); r = begun(vb_mac_session_responder_new_end(a, A(s), out, ROOM)); end(a);
        kept[2][3050] ^= 1; refused(vb_mac_session_responder_complete(r, kept[2], kept_n[2], out, ROOM)); kept[2][3050] ^= 1; end(r); look("all ended: complete refused");
    }
    k = in("key_a"); s = in("seed_a"); good(vb_mac_own_identity(A(k), A(s), out, ROOM)); done(); look("all ended: ownIdentity");
    draw("seed_a"); n = vb_mac_new_pq_identity_seed(out, ROOM); if (n != 36) return 1; done(); look("all ended: newPqIdentitySeed");

    /* What is sealed to a device's key. */
    draw("r1"); In o = in("own"), what = in("package"); keep(4, vb_mac_seal_device_package(A(o), A(what), out, ROOM), 5); look("all ended: sealDevicePackage");
    draw("r2"); o = in("own"); what = in("note"); keep(5, vb_mac_seal_unsynced_note(A(o), A(what), out, ROOM), 5); look("all ended: sealUnsyncedNote");
    for (int j = 0; j < 2; j++) {
        int32_t (*open)(const uint8_t *, size_t, const uint8_t *, size_t, const uint8_t *, size_t, uint8_t *, size_t) = j ? vb_mac_open_unsynced_note_finish : vb_mac_open_device_package_finish;
        o = in("own"); In x = in(j ? "x2" : "x1"); good(open(A(o), kept[4 + j], kept_n[4 + j], A(x), out, ROOM)); done(); look(j ? "all ended: openUnsyncedNote" : "all ended: openDevicePackage");
        o = in("own"); x = in(j ? "x2" : "x1"); n = open(A(o), kept[4 + j], kept_n[4 + j], A(x), out, 60); if (n != VB_TOO_SMALL) return 1; done(); look("all ended: the same, too small");
        kept[4 + j][40] ^= 1; o = in("own"); x = in(j ? "x2" : "x1"); refused(open(A(o), kept[4 + j], kept_n[4 + j], A(x), out, ROOM)); look("all ended: the same, refused");
    }
    n = vb_mac_qr_with_tailcat(QR, (const uint8_t *)"main", 4, (const uint8_t *)"iroh:x", 6, out, ROOM - 512); good(n); done(); look("qrWithTailcat (blood/vaults' own text grows)");
    return 0;
}

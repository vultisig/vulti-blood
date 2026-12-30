/* What the library leaves of an open vault in memory (residue_look.h).
 *
 *   residue_opening <file of residue_opening.py> */
#include "residue_look.h"

enum { BIG = 1 << 18 };
static uint8_t frame[BIG], deals[BIG], sent[3][BIG], partial[3][4096]; static size_t deals_n, sent_n[3]; static int partial_n[3];
static uint64_t twice[4];
static const uint8_t ids[3] = {1, 4, 5};
static void u32(uint8_t *p, uint32_t v) { memcpy(p, &v, 4); }
/* What lies in `from`, without its mask, behind what the frame has. */
static size_t unmask(size_t at, const uint8_t *from, size_t n) { for (size_t i = 0; i < n; i++) frame[at + i] = from[i] ^ MASK; return at + n; }
/* The numbers of a call that makes more than one object. */
static void several(int32_t n, int many) { if (n != 1 + 8 * many || out[0]) { printf("not made: %d\n", (int)n); exit(1); } memcpy(twice, out + 1, 8 * many); wipe(out, 64); }
static void keep(int i, int32_t n) { good(n); partial_n[i] = n - 5; for (int j = 5; j < n; j++) partial[i][j - 5] = out[j] ^ MASK; wipe(out, n); }
static size_t two(int a, int b) {
    size_t at = 4; u32(frame, 2);
    for (int j = 0; j < 2; j++) { int i = j ? b : a; u32(frame + at, partial_n[i]); at = unmask(at + 4, partial[i], partial_n[i]); }
    return at;
}
/* A list of one login, which has nothing but its password and a one-time code: from `at` on in `frame`. */
static size_t text(size_t at, const char *blob) { In a = in(blob); u32(frame + at, a.n); memcpy(frame + at + 4, a.p, a.n); at += 4 + a.n; lents--; wipe(a.p, ROOM); free(a.p); return at; }
static size_t login(size_t at) {
    memset(frame, 0, 1024); u32(frame, 1);
    at += 4; u32(frame + at, 8); memcpy(frame + at + 4, "bank.com", 8); at += 12 + 4;
    at = text(at, "password");
    at += 4 + 1 + 16 + 1 + 1;                                   /* notes, quick, two times, deleted, file */
    frame[at++] = 1; at = text(at, "code"); at += 8; frame[at] = 6; frame[at + 1] = 30; at += 1 + 4 + 1 + 1 + 1 + 1;
    /* passkey, edit of, history, item, login URL, owner code, retired, second factor, keeps, changes, two texts, hosts, by an agent */
    return at + 1 + 1 + 4 + 1 + 1 + 1 + 8 + 1 + 1 + 4 + 4 + 4 + 4 + 1;
}

int main(int argc, char **argv) {
    static uint8_t vault[8192], public[8192], challenge[97], head[8192], code[2][1024]; int32_t n, vault_n, public_n, text_n[2]; size_t at;
    uint64_t s[3], k[3]; const uint8_t *name = (const uint8_t *)"main"; In a;
    begin(argc, argv);
    in("password");
    if (!look("control: the password is there")) return 1;
    done();

    for (int i = 0; i < 3; i++) { n = vb_mac_setup_session_one_device(ids[i], (const uint8_t *)"c", 1, out, ROOM); several(n, 1); s[i] = twice[0]; }
    u32(deals, 3); deals_n = 4;
    for (int to = 0; to < 3; to++) { u32(frame, 3); for (int i = 0; i < 4; i++) sent[to][i] = frame[i] ^ MASK; sent_n[to] = 4; }
    for (int i = 0; i < 3; i++) {
        good(n = vb_mac_setup_session_dealing(s[i], out, ROOM)); memcpy(deals + deals_n, out + 1, n - 1); deals_n += n - 1;
        for (int to = 0; to < 3; to++) { good(n = vb_mac_setup_session_share_for(s[i], ids[to], out, ROOM)); sent[to][sent_n[to]++] = ids[i] ^ MASK; for (int j = 1; j < n; j++) sent[to][sent_n[to]++] = out[j] ^ MASK; wipe(out, n); }
    }
    for (int to = 0; to < 3; to++) { at = unmask(0, sent[to], sent_n[to]); n = vb_mac_setup_session_finalize(s[to], deals, deals_n, frame, at, out, ROOM); wipe(frame, BIG); several(n, 1); k[to] = twice[0]; }
    for (int i = 0; i < 3; i++) end(s[i]);
    look("three shares alive");

    if (draws != 20) { printf("%u draws\n", draws); return 1; }
    several(vb_mac_create_vault_unlocked(k[0], out, ROOM), 2); uint64_t v = twice[0], u = twice[1];
    look("and a vault made, its session open");
    if (vb_mac_create_vault_unlocked(k[1], out, ROOM) <= 0 || out[0] != 3) return 1;
    wipe(out, 64); look("createVaultUnlocked refused (share 4)");
    good(n = vb_mac_vault_to_bytes(v, out, ROOM)); vault_n = n - 5; memcpy(vault, out + 5, vault_n);
    good(n = vb_mac_vault_unlock_challenge(v, out, ROOM)); memcpy(challenge, out + 5, 97);
    good(n = vb_mac_key_share_public_shares(k[1], out, ROOM)); public_n = n - 5; memcpy(public, out + 5, public_n);

    n = login(4); n = vb_mac_vault_seal_entry(v, frame + 4, n - 4, out, ROOM); if (n <= 0 || out[0]) { printf("not sealed: %d\n", (int)n); return 1; }
    wipe(out, ROOM); wipe(frame, 1024); look("sealEntry, without the session");
    if (vb_mac_unlocked_vault_cosign_proof(u, (const uint8_t *)"r", 1, out, ROOM) != 36) return 1;
    look("cosignProof");
    if (vb_mac_unlocked_vault_cosign_proof_ok(u, (const uint8_t *)"r", 1, out + 4, 32, out + 64, 1) != 1 || out[64] != 1) return 1;
    look("cosignProofOk");
    n = login(4); good(at = vb_mac_unlocked_vault_cosigner_pieces(u, frame, n, 6, out, ROOM)); if (at < 60) return 1;
    wipe(out, ROOM); look("cosignerPieces");
    good(vb_mac_unlocked_vault_cosigner_pieces(u, frame, n, 5, out, ROOM) + (out[0] == 3 ? (out[0] = 0) : 0)); wipe(frame, 1024); look("cosignerPieces refused (id 5)");
    end(u); look("the session ended, the shares alive");

    for (int i = 0; i < 3; i++) keep(i, vb_mac_key_share_partial_unlock(k[i], challenge, 97, out, ROOM));
    at = two(1, 2); n = vb_mac_vault_unlock(v, public, public_n, frame, at, out, ROOM); wipe(frame, at); several(n, 1); u = twice[0];
    look("opened by 4 and 5");
    end(u); look("ended");
    at = two(0, 0); n = vb_mac_vault_unlock(v, public, public_n, frame, at, out, ROOM); wipe(frame, at); if (n <= 0 || !out[0]) return 1;
    wipe(out, 64); look("unlock refused, one device twice");
    partial[1][partial_n[1] - 5] ^= 1; at = two(0, 1); n = vb_mac_vault_unlock(v, public, public_n, frame, at, out, ROOM); wipe(frame, at); if (n <= 0 || !out[0]) return 1;
    wipe(out, 64); look("unlock refused, a wrong share of k");
    partial[1][partial_n[1] - 5] ^= 1;
    at = two(0, 1); frame[at - 1] = 'x'; n = vb_mac_vault_unlock(v, public, public_n, frame, at, out, ROOM); wipe(frame, at); if (n <= 0 || out[0] != 1) return 1;
    wipe(out, 64); look("unlock refused, no JSON");

    /* A backup's public part, and the shares as emergency codes. */
    uint8_t *p = head + 20, *w = (uint8_t *)strstr((char *)vault, "\"wrapped_m\":\""), *q = (uint8_t *)strstr((char *)public, "\"group_public\":\"");
    if (!w || !q) return 1;
    p += sprintf((char *)p, "{\"p3\":%.*s\",", (int)(strchr((char *)q + 16, '"') - (char *)q - 15), q + 15);
    p += sprintf((char *)p, "%.*s\"}", (int)(strchr((char *)w + 13, '"') - (char *)w), w);
    size_t plain = p - head - 20; memset(p, 0, 64);
    memcpy(head, "VULTIBAK\0\0\0\2", 12);
    for (int i = 0; i < 4; i++) { head[12 + i] = (4 + plain + 64) >> (24 - 8 * i); head[16 + i] = plain >> (24 - 8 * i); }
    uint64_t e[2];
    for (int i = 0; i < 2; i++) {
        a = in("passphrase"); good(n = vb_mac_seal_emergency_key(k[1 + i], A(a), name, 4, out, ROOM)); text_n[i] = n - 5; memcpy(code[i], out + 5, n - 5); done();
        a = in("passphrase"); e[i] = made(vb_mac_emergency_key_open(code[i], text_n[i], A(a), out, ROOM));
    }
    /* A picture, and both shares sealed under its key (decision 81). */
    static uint8_t rgba[512 * 384 * 4], marked[2048 * 1536 * 4 + 64], boxes[290];
    uint64_t pic = made(vb_mac_hidden_picture_new(out, ROOM));
    for (int i = 0; i < 2; i++) { good(n = vb_mac_hidden_picture_seal(pic, k[1 + i], out, ROOM)); if (n != 150) return 1; memcpy(boxes + 145 * i, out + 5, 145); }
    look("hiddenPicture.seal: shares 4 and 5");
    if (vb_mac_emergency_gallery_picture(2, 512, 384, rgba, sizeof rgba) != sizeof rgba) return 1;
    n = vb_mac_hidden_picture_hide(pic, rgba, sizeof rgba, 512, 384, marked, sizeof marked); if (n <= 0 || marked[0]) return 1;
    uint32_t pixels, side[2]; memcpy(&pixels, marked + 1, 4); memcpy(side, marked + 5 + pixels, 8);
    uint64_t found = made(vb_mac_emergency_key_from_picture(marked + 5, pixels, side[0], side[1], out, ROOM)); end(pic);
    for (int i = 0; i < 3; i++) end(k[i]);
    end(v); look("two emergency keys alive, nothing else");
    uint8_t with[4096]; size_t more = plain - 1; memcpy(with, head, 20 + more);
    more += sprintf((char *)with + 20 + more, ",\"keys\":[\"");
    for (int i = 0; i < 290; i++) { if (i == 145) more += sprintf((char *)with + 20 + more, "\",\""); more += sprintf((char *)with + 20 + more, "%02x", boxes[i]); }
    more += sprintf((char *)with + 20 + more, "\"]}"); memset(with + 20 + more, 0, 64);
    for (int i = 0; i < 4; i++) { with[12 + i] = (4 + more + 64) >> (24 - 8 * i); with[16 + i] = more >> (24 - 8 * i); }
    several(vb_mac_restore_with_picture(with, 20 + more + 64, found, out, ROOM), 4);
    look("restoreWithPicture: two shares and a session");
    for (int i = 0; i < 4; i++) end(twice[i]);
    look("those ended");
    with[20 + more - 8] ^= 1; n = vb_mac_restore_with_picture(with, 20 + more + 64, found, out, ROOM); if (n <= 0 || out[0] != 3) return 1;
    look("restoreWithPicture refused, a box changed");
    n = vb_mac_restore_with_picture(head, 20 + plain + 64, found, out, ROOM); if (n <= 0 || out[0] != 3) return 1;
    end(found); look("restoreWithPicture refused, no boxes");
    several(vb_mac_restore_unlock(head, 20 + plain + 64, e[1], e[0], out, ROOM), 4);
    look("restoreUnlock: two shares and a session");
    for (int i = 0; i < 4; i++) end(twice[i]);
    look("those ended");
    n = vb_mac_restore_unlock(head, 20 + plain + 64, e[0], e[0], out, ROOM); if (n <= 0 || out[0] != 3) return 1;
    look("restoreUnlock refused, one key twice");
    head[20 + plain - 6] ^= 1; n = vb_mac_restore_unlock(head, 20 + plain + 64, e[0], e[1], out, ROOM); if (n <= 0 || !out[0]) return 1;
    look("restoreUnlock refused, another vault's m");
    end(e[0]); end(e[1]);
    look("all ended");
    return 0;
}

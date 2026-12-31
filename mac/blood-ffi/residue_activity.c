/* What the library leaves in memory of the activity, decoy and backup calls (residue_look.h).
 * The vault is made as residue_opening.c makes it, of the same draws.
 *
 *   residue_activity <file of residue_activity.py> */
#define getentropy of_the_plan
#include "residue_look.h"
#undef getentropy
/* The same draws till the vault is made. Of the hundreds after them, some would be m over again: others. */
int getentropy(void *to, size_t n) {
    static uint64_t x = 1;
    of_the_plan(to, n);
    if (draws > 22) for (size_t j = 0; j < n; j++) { x = x * 6364136223846793005u + 1442695040888963407u; ((uint8_t *)to)[j] = (uint8_t)(x >> 33); }
    return 0;
}

enum { BIG = 1 << 18 };
static uint8_t frame[BIG], deals[BIG], sent[3][BIG], big[1 << 20]; static size_t deals_n, sent_n[3];
static uint64_t twice[4];
static const uint8_t ids[3] = {1, 4, 5};
static void u32(uint8_t *p, uint32_t v) { memcpy(p, &v, 4); }
/* What lies in `from`, without its mask, behind what the frame has. */
static size_t unmask(size_t at, const uint8_t *from, size_t n) { for (size_t i = 0; i < n; i++) frame[at + i] = from[i] ^ MASK; return at + n; }
/* The numbers of a call that makes more than one object. */
static void several(int32_t n, int many) { if (n != 1 + 8 * many || out[0]) { printf("not made: %d\n", (int)n); exit(1); } memcpy(twice, out + 1, 8 * many); wipe(out, 64); }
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

/* The answer is u8 0, whatever else; wiped. */
static void fine(int32_t n) { good(n); wipe(out, ROOM); }
/* A refusal with a reason. */
static void no(int32_t n, const char *when) { if (n < 1 || !out[0]) { printf("not refused: %d\n", (int)n); exit(1); } wipe(out, 128); look(when); }
/* An event: from `at` on in `frame`. */
static size_t happened(size_t at, const char *kind) {
    memset(frame + at, 0, 1024);
    frame[at] = 1; frame[at + 4] = (uint8_t)*kind;               /* an id */
    at += 4 + 1 + 8 + 1; u32(frame + at, strlen(kind)); memcpy(frame + at + 4, kind, strlen(kind)); at += 4 + strlen(kind);
    at = text(at, "site"); at = text(at, "name"); frame[at] = 1;
    return at + 5;
}

int main(int argc, char **argv) {
    static uint8_t head[1 << 16]; int32_t n, head_n; size_t at; uint64_t s[3], k[3];
    begin(argc, argv);
    in("password"); in("site");
    if (!look("control: the password and the site are there")) return 1;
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

    several(vb_mac_unlocked_vault_create_decoy(u, k[1], out, ROOM), 1); uint64_t d = twice[0]; look("createDecoy");
    several(vb_mac_unlocked_vault_open_decoy(u, d, out, ROOM), 1); uint64_t du = twice[0]; look("openDecoy: its session open");
    no(vb_mac_unlocked_vault_open_decoy(u, v, out, ROOM), "openDecoy refused (no decoy)");
    n = login(4); fine(vb_mac_unlocked_vault_code_pieces(u, frame, n, 1, out, ROOM)); wipe(frame, 1024); look("codePieces");
    n = login(4); n = vb_mac_unlocked_vault_code_pieces(u, frame, n, 0, out, ROOM); wipe(frame, 1024); no(n, "codePieces refused (device 0)");

    several(vb_mac_activity_box_new(out, ROOM), 1); uint64_t b = twice[0]; look("a box");
    n = login(4); n = vb_mac_unlocked_vault_set_activity_decoy(u, b, d, frame, n, out, ROOM); wipe(frame, 1024); fine(n); look("setActivityDecoy");
    n = login(4); n = vb_mac_unlocked_vault_set_activity_decoy(u, b, v, frame, n, out, ROOM); wipe(frame, 1024); no(n, "setActivityDecoy refused (no decoy)");
    for (int i = 0; i < 3; i++) {
        In place = in("site"), name = in("name");
        u32(frame, 1); u32(frame + 4, 8); memcpy(frame + 8, "bank.com", 8); u32(frame + 16, 0); at = text(20, "password");
        n = vb_mac_activity_box_record(b, v, (const uint8_t *)"get", 3, A(place), A(name), frame, at, 1800000000, out, ROOM);
        wipe(frame, 1024); done(); fine(n);
    }
    look("activityBoxRecord");
    good(n = vb_mac_unlocked_vault_open_activity_box(u, b, 1, out, ROOM) - 3 > 0 ? (wipe(out, ROOM), 1) : 0); look("openActivityBox");
    if (vb_mac_unlocked_vault_open_activity_box(du, b, 1, big, sizeof big) < 100) return 1;
    wipe(big, sizeof big); look("openActivityBox of the decoy");

    const uint8_t *none = (const uint8_t *)"{\"records\":{},\"retired\":{}}"; uint64_t l, dl, l2;
    several(vb_mac_vault_log_from_bytes(none, 27, out, ROOM), 1); l = twice[0];
    several(vb_mac_vault_log_from_bytes(none, 27, out, ROOM), 1); dl = twice[0];
    n = login(4); good(n = vb_mac_vault_seal_entry(v, frame + 4, n - 4, out, ROOM)); wipe(frame, 1024);
    if (vb_mac_vault_log_add(l, out + 5, n - 5, big, 1) != 1) return 1;
    wipe(out, n); look("a login in the log, not read yet");
    at = happened(4, "unlock"); u32(frame, 1); n = vb_mac_unlocked_vault_add_activity(u, v, l, 1, frame, at, 1800000000, out, ROOM); wipe(frame, 2048); if (n != 2 || !out[1]) return 1;
    wipe(out, 8); look("addActivity: the session has read the log");
    at = happened(4, "renamed"); u32(frame, 1); n = vb_mac_unlocked_vault_add_activity(du, d, dl, 1, frame, at, 1800000001, out, ROOM); wipe(frame, 2048); if (n != 2 || !out[1]) return 1;
    wipe(out, 8); look("addActivity in the decoy");
    n = login(4); n = vb_mac_unlocked_vault_keep_decoy_activity(u, v, l, d, dl, 1, frame, n, 1800000002, out, ROOM); wipe(frame, 1024); if (n != 3 || !out[2]) return 1;
    wipe(out, 8); look("keepDecoyActivity");
    n = login(4); n = vb_mac_unlocked_vault_keep_decoy_activity(u, v, l, v, dl, 1, frame, n, 1800000003, out, ROOM); wipe(frame, 1024); no(n, "keepDecoyActivity refused (no decoy)");

    good(head_n = vb_mac_unlocked_vault_backup_header(u, v, k[0], l, (const uint8_t *)"\0\0\0\0", 4, 1, 1800000000, big, sizeof big) > 0 && !big[0] ? (out[0] = 0, 1) : 0);
    memcpy(&head_n, big + 1, 4); if (head_n > (int)sizeof head) return 1;
    memcpy(head, big + 5, head_n); look("backupHeader");
    no(vb_mac_unlocked_vault_backup_header(u, d, k[0], l, (const uint8_t *)"\0\0\0\0", 4, 1, 1, out, ROOM), "backupHeader refused (another vault)");
    { uint8_t boxes[290] = { 4 }; boxes[145] = 4;
      if (vb_mac_unlocked_vault_backup_header_with_keys(u, v, k[0], l, (const uint8_t *)"\0\0\0\0", 4, 1, 1800000000, boxes, 290, big, sizeof big) < head_n || big[0]) return 1;
      look("backupHeaderWithKeys"); }
    good(n = vb_mac_unlocked_vault_open_backup(u, v, head, head_n, out, ROOM)); memcpy(&l2, out + n - 8, 8); look("openBackup");
    no(vb_mac_unlocked_vault_open_backup(du, d, head, head_n, out, ROOM), "openBackup refused (another session)");
    head[head_n - 1] ^= 1; no(vb_mac_unlocked_vault_open_backup(u, v, head, head_n, out, ROOM), "openBackup refused (changed)");

    end(du); look("the decoy's session ended");
    end(u); look("the session ended, the shares alive");
    for (int i = 0; i < 3; i++) end(k[i]);
    look("the shares ended; the boxes and logs alive");
    end(v); end(d); end(b); end(l); end(dl); end(l2);
    look("ended: with sites and names, which no port wipes");
    secrets_only();
    return look("all ended") != 0;
}

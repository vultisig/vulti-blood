/* What sealing, reconciling, resolving and mirroring leave in memory (residue_look.h).
 *
 *   residue_log <file of residue_log.py> */
#include "residue_look.h"

enum { BIG = 1 << 18 };
static uint8_t frame[BIG], deals[BIG], sent[3][BIG], sealed[8][1 << 15]; static size_t deals_n, sent_n[3], sealed_n[8];
static uint64_t twice[4];
static const uint8_t ids[3] = {1, 4, 5};
static void u32(uint8_t *p, uint32_t v) { memcpy(p, &v, 4); }
static size_t unmask(size_t at, const uint8_t *from, size_t n) { for (size_t i = 0; i < n; i++) frame[at + i] = from[i] ^ MASK; return at + n; }
static void several(int32_t n, int many) { if (n != 1 + 8 * many || out[0]) { printf("not made: %d\n", (int)n); exit(1); } memcpy(twice, out + 1, 8 * many); wipe(out, 64); }

/* An entry of the wire, from `at` on in `frame`. A name in `with` that is an input is that input. */
static size_t at_;
static void raw(const char *s) { size_t n = strlen(s); u32(frame + at_, n); memcpy(frame + at_ + 4, s, n); at_ += 4 + n; }
static void secret(const char *blob) { In a = in(blob); u32(frame + at_, a.n); memcpy(frame + at_ + 4, a.p, a.n); at_ += 4 + a.n; lents--; wipe(a.p, ROOM); free(a.p); }
static void n64(uint64_t v) { memcpy(frame + at_, &v, 8); at_ += 8; }
static void b(uint8_t v) { frame[at_++] = v; }
enum { LOGIN, CARD, FILE_, SAVE };
static void entry(int kind, const char *id, const char *user, const char *password, uint64_t at, int piece) {
    raw(id); raw(kind == CARD || kind == FILE_ ? "" : "bank.com"); raw(user);
    if (password) secret(password); else raw("");
    if (kind == LOGIN) secret("notes"); else raw("");
    b(0); n64(1000); n64(at); b(0);
    b(kind == FILE_); if (kind == FILE_) { raw("f"); raw("f.pdf"); raw("a/b"); n64(5); raw("b10b"); secret("filekey"); raw(""); }
    b(kind == LOGIN); if (kind == LOGIN) { secret("code"); raw(""); raw(""); b(6); u32(frame + at_, 30); at_ += 4; b(0); b(piece); b(0); b(0); }
    /* No save is for a login with a passkey. */
    int key = kind == LOGIN && strcmp(id, "e1"); b(key); if (key) { raw("bank.com"); raw("cred"); raw("user"); raw("al"); raw(""); secret("passkey"); n64(1000); }
    b(0);
    if (kind == LOGIN) { u32(frame + at_, 1); at_ += 4; secret("earlier"); n64(999); } else { u32(frame + at_, 0); at_ += 4; }
    b(kind == CARD); if (kind == CARD) { raw("card"); raw("a card"); u32(frame + at_, 1); at_ += 4; raw("number"); secret("field"); raw(""); }
    b(0); b(0); n64(0); b(0); b(0); u32(frame + at_, 0); at_ += 4; raw(""); raw(""); u32(frame + at_, 0); at_ += 4; b(0);
}
static uint64_t v, u, l;
static void keep(int i, int32_t n) { good(n); sealed_n[i] = n - 5; memcpy(sealed[i], out + 5, n - 5); wipe(out, n); wipe(frame, at_); at_ = 0; }
static void put(int i) { if (vb_mac_vault_log_add(l, sealed[i], sealed_n[i], out, 1) != 1) exit(1); }
static int32_t reconcile(uint64_t now) {
    static uint8_t much[1 << 20]; int32_t n = vb_mac_unlocked_vault_reconcile(u, v, l, now, much, sizeof much);
    if (n <= 0 || much[0]) { printf("not reconciled: %d\n", (int)n); exit(1); }
    /* The first save's record, when one waits: a 64 digit text right after the count of saves is what is looked for by the caller. */
    memcpy(frame, much, n < BIG ? n : BIG); wipe(much, n);
    return n;
}

int main(int argc, char **argv) {
    int32_t n; size_t at; uint64_t s[3], k[3];
    begin(argc, argv);
    in("notes"); if (!look("control: the notes are there")) return 1;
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
    if (draws != 20) { printf("%u draws\n", draws); return 1; }
    several(vb_mac_create_vault_unlocked(k[0], out, ROOM), 2); v = twice[0]; u = twice[1];
    for (int i = 0; i < 3; i++) end(k[i]);
    several(vb_mac_vault_log_new(out, ROOM), 1); l = twice[0];
    look("a vault open, its shares ended");

    entry(LOGIN, "e1", "al", "password", 1000, 0); n = vb_mac_unlocked_vault_seal_entry(u, v, frame, at_, out, ROOM); keep(0, n); look("sealEntry, a login");
    entry(LOGIN, "e1", "al", "newer", 1001, 0); frame[0] = 2; n = vb_mac_unlocked_vault_seal_entry(u, v, frame, at_, out, ROOM); keep(1, n);
    entry(LOGIN, "e2", "bo", "short", 1000, 0); keep(2, vb_mac_unlocked_vault_seal_entry(u, v, frame, at_, out, ROOM));
    entry(CARD, "e3", "", NULL, 1000, 0); keep(3, vb_mac_unlocked_vault_seal_entry(u, v, frame, at_, out, ROOM));
    entry(FILE_, "e4", "", NULL, 1000, 0); keep(4, vb_mac_unlocked_vault_seal_entry(u, v, frame, at_, out, ROOM));
    entry(SAVE, "s1", "al", "saved", 1002, 0); keep(5, vb_mac_vault_seal_entry(v, frame, at_, out, ROOM));
    entry(SAVE, "s2", "cy", "saved", 1002, 0); keep(6, vb_mac_vault_seal_entry(v, frame, at_, out, ROOM));
    look("all sealed, none read");
    entry(LOGIN, "e5", "al", "password", 1000, 3); n = vb_mac_unlocked_vault_seal_entry(u, v, frame, at_, out, ROOM); wipe(frame, at_); if (n <= 0 || out[0] != 1) return 1;
    wipe(out, n); at_ = 0; look("sealEntry refused, a piece of a code");
    entry(LOGIN, "e5", "al", "password", 1000, 0); n = vb_mac_unlocked_vault_seal_entry(u, v, frame, at_, out, 900); if (n != -2) return 1;
    look("sealEntry, too little room (the frame is ours)");
    n = vb_mac_unlocked_vault_seal_entry(u, v, frame, at_ - 1, out, ROOM); wipe(frame, at_); at_ = 0; if (n != -1) return 1;
    look("sealEntry, a frame cut short");

    for (int i = 0; i < 7; i++) put(i);
    if (vb_mac_unlocked_vault_reconcile(u, v, l, 2000, out, 4096) != -2) return 1;
    look("reconcile, too little room: all is read");
    n = reconcile(2000);
    /* The save waits: its record is the one text of 64 hex digits that begins with the hash of what was sealed. */
    char record[65] = {0};
    for (int32_t i = 4; i + 64 < n && !record[0]; i++) if (frame[i - 4] == 64 && !frame[i - 3] && !frame[i - 2]) { int j = 0; while (j < 64 && strchr("0123456789abcdef", frame[i + j])) j++; if (j == 64) memcpy(record, frame + i, 64); }
    wipe(frame, n); if (!record[0]) { puts("no save waits"); return 1; }
    look("reconcile: merged, one save taken in, one waits");
    n = reconcile(2000); wipe(frame, n); look("reconcile again");
    n = vb_mac_unlocked_vault_resolve(u, v, l, (const uint8_t *)record, 64, (const uint8_t *)"\0\2\0\0\0e1", 7, 2001, out, ROOM); if (n != 1 || out[0]) return 1;
    look("resolve, the login updated");
    n = vb_mac_unlocked_vault_resolve(u, v, l, (const uint8_t *)record, 64, (const uint8_t *)"\2", 1, 2001, out, ROOM); if (n != 1 || out[0] != 4) return 1;
    look("resolve refused, it is gone");
    n = reconcile(2002); wipe(frame, n); look("reconcile, after it");

    /* A decoy that follows two entries, in a log of its own; then one of them alone. */
    several(vb_mac_vault_log_new(out, ROOM), 1); uint64_t d = twice[0];
    at_ = 4; entry(LOGIN, "w1", "al", "password", 1000, 0); entry(CARD, "w2", "", NULL, 1000, 0); u32(frame, 2);
    n = vb_mac_unlocked_vault_mirror(u, v, d, frame, at_, 3000, out, ROOM); wipe(frame, at_); if (n != 2 || out[0] || !out[1]) return 1;
    look("mirror of two entries");
    at_ = 4; entry(LOGIN, "w1", "al", "newer", 1000, 0); u32(frame, 1);
    n = vb_mac_unlocked_vault_mirror(u, v, d, frame, at_, 3001, out, ROOM); wipe(frame, at_); if (n != 2 || out[0] || !out[1]) return 1;
    look("mirror of one, changed");
    /* MANY=1: 150 logins more with one short password, so that every list that holds entries grows. */
    at_ = 0;
    for (int i = 0; getenv("MANY") && i < 150; i++) {
        char id[16], user[16]; sprintf(id, "m%d", i * 7919 % 1000); sprintf(user, "u%d", i);
        entry(LOGIN, id, user, "short", 1000 + i, 0); keep(7, vb_mac_unlocked_vault_seal_entry(u, v, frame, at_, out, ROOM)); put(7);
    }
    if (getenv("MANY")) for (int i = 0; i < 4; i++) {
        if (vb_mac_unlocked_vault_open_some(u, l, 40, out, ROOM) != 1) return 1;
        look("some of 150 more opened");
        /* MANY=2: a Lock between two parts. */
        if (i == 1 && atoi(getenv("MANY")) == 2) { end(u); look("the session ended between two parts"); end(d); end(l); end(v); return look("all ended") != 0; }
    }
    if (getenv("MANY")) for (int i = 0; i < 2; i++) { n = reconcile(4000); wipe(frame, BIG); look("reconcile of 150 more"); }
    end(u); look("the session ended, the vault and the logs alive");
    end(d); end(l); end(v);
    return look("all ended") != 0;
}

/* A short password that 150 logins have, through each call that is given logins and keeps no object, or one that
 * is ended: a text of up to 23 bytes lies in the value that has it, and a list that grows leaves it behind.
 *
 *   residue_short <file of residue_short.py>
 *
 * Then once more with the text where a person's names lie: the username, a file's label, name and folder, a code's
 * account, the second factor's address, the label. These are counted and fail nothing: a port may leave them. */
#include "residue_look.h"

enum { BIG = 1 << 18, MANY = 150 };
static uint8_t frame[BIG], much[1 << 20]; static size_t at_;
static void raw(const char *s) { uint32_t n = strlen(s); memcpy(frame + at_, &n, 4); memcpy(frame + at_ + 4, s, n); at_ += 4 + n; }
static int bad;
static uint8_t masked[64]; static uint32_t masked_n;
static void secret(void) { memcpy(frame + at_, &masked_n, 4); for (uint32_t i = 0; i < masked_n; i++) frame[at_ + 4 + i] = masked[i] ^ MASK; at_ += 4 + masked_n; }
static void n64(uint64_t v) { memcpy(frame + at_, &v, 8); at_ += 8; }
static void n32(uint32_t v) { memcpy(frame + at_, &v, 4); at_ += 4; }
static void b(uint8_t v) { frame[at_++] = v; }
/* 0: the secrets are the text. Else what is not secret but a person's. */
static int names;
static void either(int is, const char *s) { if (is) secret(); else raw(s); }
/* A login: the password, the notes, a code's secret and an earlier password are all the one text. */
static void login(int i, int code) {
    char id[16], host[32], user[16]; sprintf(id, "id%d", i * 7919 % 1000); sprintf(host, "site%d.com", i % 40); sprintf(user, "u%d", i);
    raw(id); raw(host); either(names, user); either(!names, "pw"); either(!names, "");
    b(0); n64(1000); n64(1000 + i); b(0);
    int file = names && i % 3 == 0; b(file); if (file) { secret(); secret(); raw("t"); n64(5); raw("b10b"); raw("key"); secret(); }
    code |= names && !file; b(code); if (code) { either(!names, "JBSWY3DPEHPK3PXP"); raw(""); either(names, ""); b(6); n32(30); b(0); b(0); b(0); b(0); }
    b(0); b(0); n32(1); either(!names, "old"); n64(999);
    b(0); b(0); b(0); n64(0); b(names); if (names) { raw("email"); secret(); }
    b(0); n32(0); raw(""); either(names, ""); n32(0); b(0);
}
static void logins(int n, int code) { at_ = 0; n32(n); for (int i = 0; i < n; i++) login(i, code); }
static void after(const char *what, int32_t n) { if (n < 0) { printf("%s: refused, %d\n", what, (int)n); exit(1); } wipe(much, sizeof much); wipe(frame, BIG); if (look(names ? what + 11 : what) && !names) bad = 1; }
static uint64_t held(int32_t n) { if (n != 9 || much[0]) { printf("not made: %d\n", (int)n); exit(1); } uint64_t h; memcpy(&h, much + 1, 8); return h; }
#define LIST frame, at_
#define OUT much, sizeof much
static const uint8_t none[8] = {0};

int main(int argc, char **argv) {
    begin(argc, argv);
    { In a = in("short"); if (!look("control: the text is there")) return 1; masked_n = a.n; for (size_t i = 0; i < a.n; i++) masked[i] = a.p[i] ^ MASK; done(); }
    int32_t n;
    for (names = 0; names < 2; names++) {
    if (names) puts("names, no secrets: what is left of them");
    logins(MANY, 0); n = vb_mac_logins_csv(LIST, OUT); after("all ended: loginsCsv", n);
    logins(MANY, 0); n = vb_mac_changed_since(LIST, 1050, none, 4, OUT); after("all ended: changedSince", n);
    logins(MANY, 0); n = vb_mac_quick_find_in_entries_ranked(LIST, none, 4, (const uint8_t *)"site3", 5, OUT); after("all ended: quickFindInEntriesRanked", n);
    logins(MANY, 0); end(held(vb_mac_quick_store_rebuild_begin(LIST, 20, OUT))); after("all ended: a rebuild that was begun", 1);
    logins(MANY, 0); end(held(vb_mac_entry_index_new(LIST, none, 4, OUT))); after("all ended: an EntryIndex", 1);
    logins(MANY, 0); { static uint8_t twice[BIG]; size_t t = at_; memcpy(twice, frame, t); n = vb_mac_import_not_in(LIST, twice, t, OUT); wipe(twice, BIG); after("all ended: importNotIn", n); }
    logins(MANY, 0); frame[at_ - 1] = 9; n = vb_mac_logins_csv(LIST, OUT); if (n != -1) return 1; after("all ended: a frame whose last byte is none", 1);
    }
    return bad;
}

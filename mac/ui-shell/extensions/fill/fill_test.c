// The library of the AutoFill extension, called as AutoFill.m calls it, on Linux over fill_stand.blood: main thread and work thread, every end, and what
// must be refused. Prints what went wrong; the last line counts.
#include "vulti_fill.h"
#include <dirent.h>
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <sys/time.h>
#include <time.h>
#include <unistd.h>

enum { TYPE = 1, SEARCH, PICK, PICK_KEY, SIGN_IN, USE_PASSWORD, SAVE, CANCEL };
enum { ENDED = 1, WORK = 2, WAITS = 4, HERE = 8 };
static int checks, wrong;
static char at[256];
#define CHECK(yes) do { checks++; if (!(yes)) { wrong++; printf("line %d: %s\n", __LINE__, #yes); } } while (0)
#define S(s) (const uint8_t *)(s), strlen(s)

static void put(const char *name, const char *text) { char p[400]; snprintf(p, sizeof p, "%s/%s", at, name); FILE *f = fopen(p, "w"); if (f) { fputs(text, f); fclose(f); } }
static void gone(const char *name) { char p[400]; snprintf(p, sizeof p, "%s/%s", at, name); unlink(p); }
static const char *got(const char *name) {
    static char b[65536]; char p[400]; snprintf(p, sizeof p, "%s/%s", at, name);
    FILE *f = fopen(p, "r"); size_t n = f ? fread(b, 1, sizeof b - 1, f) : 0; b[n] = 0; if (f) fclose(f); return b;
}
/// What was asked since the last time.
static const char *asked(void) { static char b[65536]; snprintf(b, sizeof b, "%s", got("log")); gone("log"); return b; }

static uint64_t open_as(int kind, const char *site, const char *rp, const uint8_t *ids, size_t ids_len) {
    static const uint8_t hash[32] = {7}, handle[3] = {1, 2, 3}; char folder[300]; snprintf(folder, sizeof folder, "%s/group", at);
    return vulti_fill_open(kind, S(site), S(rp), S("jo"), handle, 3, hash, 32, ids, ids_len, S(folder), S("en"), S("{}"));
}
static void *run(void *w) { return (void *)(uintptr_t)vulti_fill_run((uint64_t)(uintptr_t)w); }
/// Does the work there is on a thread of its own, as a queue does, until there is none.
static int64_t go(uint64_t h, int64_t s) {
    for (int i = 0; i < 4 && (s & WORK); i++) {
        pthread_t t; void *g = 0; uint64_t w = vulti_fill_work(h);
        pthread_create(&t, 0, run, (void *)(uintptr_t)w); pthread_join(t, &g);
        s = vulti_fill_land(h, (uint64_t)(uintptr_t)g);
    }
    return s;
}
static int64_t tell(uint64_t h, int what, uint64_t i, const char *text) { return go(h, vulti_fill_tell(h, what, i, S(text))); }
static const char *panel(uint64_t h) {
    static uint8_t b[65536]; int64_t n = vulti_fill_panel(h, b, 0);
    if (n <= 0 || n >= (int64_t)sizeof b || vulti_fill_panel(h, b, (size_t)n) != n) return "";
    b[n] = 0; return (char *)b;
}
/// Part `k` of an end as text, "-" where there is none.
static const char *part(uint64_t e, int k) {
    static char b[4096]; int64_t n = vulti_fill_part(e, (uint64_t)k, (uint8_t *)b, sizeof b - 1);
    if (n < 1) return "-"; b[n - 1] = 0; return b;
}
static int64_t kind(uint64_t e) { return vulti_fill_part(e, 0, 0, 0); }
static int says(uint64_t h, const char *t) { return strstr(panel(h), t) != 0; }

/// How many files lie in a folder; -1: there is none.
static int count(const char *p) { DIR *d = opendir(p); if (!d) return -1; int n = 0; for (struct dirent *e; (e = readdir(d));) n += e->d_name[0] != '.'; closedir(d); return n; }

int main(void) {
    alarm(60); snprintf(at, sizeof at, "%s", getenv("VULTI_STAND") ? getenv("VULTI_STAND") : "/nowhere");
    int64_t stocked = vulti_fill_stock(); CHECK(stocked == HERE);
    if (stocked != HERE) { printf("%s%s", vulti_fill_last_trap_msg() ? vulti_fill_last_trap_msg() : "", got("log")); return 1; }

    // One login of the site: one check, and it goes back.
    uint64_t h = open_as(1, "https://only.example/login?a=1", "", 0, 0);
    CHECK(h != 0);
    int64_t s = tell(h, 0, 0, "");
    CHECK(s == (HERE | ENDED));
    uint64_t e = vulti_fill_end(h);
    CHECK(kind(e) == 5 && !strcmp(part(e, 1), "eve") && !strcmp(part(e, 2), "pass three") && !strcmp(part(e, 3), "-"));
    // Too small a room: how long it is, and nothing written.
    uint8_t little[4] = {9, 9, 9, 9};
    CHECK(vulti_fill_part(e, 2, little, 4) == 11 && little[0] == 9);
    CHECK(vulti_fill_listed(e) == HERE && !strcmp(asked(), "person Get only.example\ndone\n"));
    CHECK(vulti_fill_forget(e) == HERE && vulti_fill_forget(e) == -1 && kind(e) == -1);
    // Its end was given: from here on a second one is a no.
    e = vulti_fill_end(h); CHECK(kind(e) == 1); vulti_fill_forget(e);
    CHECK(vulti_fill_close(h) == HERE && vulti_fill_close(h) == -1 && vulti_fill_tell(h, CANCEL, 0, S("")) == -1 && vulti_fill_panel(h, little, 4) == -1);

    // Two: the person picks. The panel has the names and no password.
    h = open_as(1, "bank.com", "", 0, 0);
    s = vulti_fill_tell(h, 0, 0, S(""));
    CHECK(s == (HERE | WORK) && says(h, "{\"shape\":\"wait\",\"text\":\"\"}") && says(h, "\"off\":true"));
    s = go(h, s);
    CHECK(s == HERE && says(h, "\"text\":\"ada\"") && says(h, "\"text\":\"bob\"") && !says(h, "pass ") && vulti_fill_end(h) == 0 && vulti_fill_work(h) == 0);
    CHECK(tell(h, PICK, 9, "") == HERE && tell(h, 99, 0, "") == HERE && tell(h, PICK, 1, "") == (HERE | ENDED));
    e = vulti_fill_end(h); CHECK(!strcmp(part(e, 1), "bob") && !strcmp(part(e, 2), "pass two")); vulti_fill_forget(e); vulti_fill_close(h);

    // What is typed; a no at the check leaves the panel as it was, and Cancel ends it.
    h = open_as(1, "", "", 0, 0); asked();
    CHECK(tell(h, 0, 0, "") == HERE && !*asked());
    CHECK(tell(h, TYPE, 0, "only") == HERE && !*asked());
    put("no", ""); CHECK(tell(h, SEARCH, 0, "") == HERE && !strcmp(asked(), "person Get only\n") && !says(h, "eve")); gone("no");
    CHECK(tell(h, SEARCH, 0, "") == HERE && says(h, "\"text\":\"eve\"") && tell(h, CANCEL, 0, "") == (HERE | ENDED));
    e = vulti_fill_end(h); CHECK(kind(e) == 1); vulti_fill_forget(e); vulti_fill_close(h);

    // A code's field, and the system's list then names that login; a password's of the same login too.
    asked();
    h = open_as(2, "otp.example", "", 0, 0); CHECK(tell(h, 0, 0, "") == (HERE | ENDED));
    e = vulti_fill_end(h); CHECK(kind(e) == 6 && strlen(part(e, 1)) == 6); vulti_fill_listed(e);
    CHECK(strstr(asked(), "done\nunlist otp.example\nlist code otp.example ann\n") != 0); vulti_fill_forget(e); vulti_fill_close(h);
    h = open_as(1, "otp.example", "", 0, 0); tell(h, 0, 0, ""); e = vulti_fill_end(h); vulti_fill_listed(e);
    CHECK(kind(e) == 5 && strstr(asked(), "list code otp.example ann\n") != 0); vulti_fill_forget(e); vulti_fill_close(h);

    // A code that needs the other device: the app is told, the panel waits, and what comes back is filled.
    h = open_as(2, "half.example", "", 0, 0); CHECK(tell(h, 0, 0, "") == (HERE | WAITS));
    CHECK(says(h, "Waiting for the code") && strstr(asked(), "post\n") != 0);
    const char *left = got("group/codes-out.json"), *id = strstr(left, "\"id\":\"");
    CHECK(id != 0 && strstr(left, "\"back\":true") != 0);
    if (id) {
        char in[400]; snprintf(in, sizeof in, "{\"v\":1,\"codes\":[{\"id\":\"%.36s\",\"until\":%ld,\"code\":\"123456\"}]}", id + 6, (long)time(0) + 20);
        CHECK(tell(h, 0, 0, "") == (HERE | WAITS)); put("group/codes-in.json", in);
        CHECK(tell(h, 0, 0, "") == (HERE | ENDED)); e = vulti_fill_end(h); CHECK(!strcmp(part(e, 1), "123456"));
        // It was not filled from here, so nothing names it.
        vulti_fill_listed(e); CHECK(!*asked()); vulti_fill_forget(e);
    }
    vulti_fill_close(h);

    // A new passkey, listed; not made twice; and signed in with.
    h = open_as(5, "", "shop.example", 0, 0);
    CHECK(tell(h, 0, 0, "") == HERE && !*asked() && says(h, "Save a passkey") && tell(h, SAVE, 0, "") == (HERE | ENDED));
    e = vulti_fill_end(h); uint8_t key[260]; int64_t n = vulti_fill_part(e, 1, key + 4, 256) - 1;
    CHECK(kind(e) == 8 && n > 0 && vulti_fill_part(e, 2, 0, 0) > 100);
    vulti_fill_listed(e); char want[100]; snprintf(want, sizeof want, "list passkey shop.example jo %d 3\n", (int)n); CHECK(strstr(asked(), want) != 0);
    vulti_fill_forget(e); vulti_fill_close(h);
    key[0] = (uint8_t)n; key[1] = key[2] = key[3] = 0;
    h = open_as(5, "", "shop.example", key, (size_t)n + 4); tell(h, 0, 0, ""); CHECK(tell(h, SAVE, 0, "") == (HERE | ENDED)); e = vulti_fill_end(h); CHECK(kind(e) == 4); vulti_fill_forget(e); vulti_fill_close(h);
    h = open_as(4, "", "shop.example", key, (size_t)n + 4); CHECK(tell(h, 0, 0, "") == (HERE | ENDED)); e = vulti_fill_end(h);
    uint8_t again[256]; CHECK(kind(e) == 7 && vulti_fill_part(e, 1, again, 256) == n + 1 && !memcmp(again, key + 4, (size_t)n) && vulti_fill_part(e, 2, 0, 0) == 4 && vulti_fill_part(e, 3, 0, 0) > 32 && vulti_fill_part(e, 4, 0, 0) > 60);
    vulti_fill_forget(e); vulti_fill_close(h);
    // Beside a password it waits to be picked; and from there to the page's passwords.
    h = open_as(3, "bank.com", "shop.example", 0, 0); CHECK(tell(h, 0, 0, "") == HERE && says(h, "Passkey · shop.example") && says(h, "Password · bank.com"));
    CHECK(tell(h, USE_PASSWORD, 0, "") == HERE && says(h, "\"text\":\"ada\"") && !says(h, "Passkey")); vulti_fill_close(h);

    // No key, or no folder: that there is no vault here. Nobody is asked, and no store is read.
    asked(); put("nokey", "");
    for (int k = 1; k <= 5; k++) { h = open_as(k, "only.example", "shop.example", 0, 0); CHECK(tell(h, 0, 0, "") == HERE && tell(h, SIGN_IN, 0, "") == HERE && tell(h, SAVE, 0, "") == HERE && says(h, "No vault on this device.") && !*asked()); vulti_fill_close(h); }
    gone("nokey");
    h = vulti_fill_open(1, S("only.example"), 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, S("de"), S("{\"Cancel\":\"Abbrechen\"}"));
    CHECK(tell(h, 0, 0, "") == HERE && says(h, "No vault on this device.") && says(h, "Abbrechen") && !*asked()); vulti_fill_close(h);

    // The panel goes while the work runs: what comes is nobody's, and is wiped.
    h = open_as(1, "bank.com", "", 0, 0); vulti_fill_tell(h, 0, 0, S("")); uint64_t w = vulti_fill_work(h); vulti_fill_close(h);
    uint64_t g = vulti_fill_run(w); CHECK(g != 0 && vulti_fill_land(h, g) == -1 && vulti_fill_forget(g) == -1 && vulti_fill_run(w) == 0);
    // Work that came to nothing is a no; numbers that are none, and an ask that is none.
    h = open_as(1, "bank.com", "", 0, 0); vulti_fill_tell(h, 0, 0, S("")); vulti_fill_forget(vulti_fill_work(h)); CHECK(vulti_fill_land(h, 0) == HERE && !says(h, "ada")); vulti_fill_close(h);
    for (uint64_t x = 0; x < 3; x++) CHECK(vulti_fill_close(x * 0x100000001ull) == -1 && vulti_fill_forget(x) == -1 && vulti_fill_run(x) == 0 && vulti_fill_listed(x) == -1 && vulti_fill_end(x) == 0);
    CHECK(open_as(0, "a", "b", 0, 0) == 0 && open_as(6, "a", "b", 0, 0) == 0 && open_as(4, "", "b", key, 3) == 0 && open_as(4, "", "b", (const uint8_t *)"\377\377\377\377a", 5) == 0);

    // The language.
    const char *lists[][2] = {{"", "en"}, {"de-CH\nen", "de"}, {"en-GB\nde", "en"}, {"pt-PT", "pt-BR"}, {"zh-Hant-TW\nja-JP", "ja"}, {"zh-TW", "en"}, {"zh-Hans-HK", "zh-Hans"}, {"zh-CN", "zh-Hans"}, {"zh", "zh-Hans"}, {"tlh\nsv\nfr_CA", "fr"}};
    for (size_t k = 0; k < sizeof lists / sizeof *lists; k++) { char l[16] = {0}; int64_t m = vulti_fill_language(S(lists[k][0]), (uint8_t *)l, 16); CHECK(m == (int64_t)strlen(l) && !strcmp(l, lists[k][1])); }

    // A device with two vaults: while a panel is up, a file says so to the app; with it closed there is none. With one vault none is made.
    char beside[400], holds[420]; snprintf(beside, sizeof beside, "%s/group/second-vault", at); snprintf(holds, sizeof holds, "%s/holds", beside);
    h = open_as(1, "only.example", "", 0, 0); CHECK(count(beside) == -1); vulti_fill_close(h);
    mkdir(beside, 0700); h = open_as(1, "only.example", "", 0, 0); CHECK(count(holds) == 1);
    // And one of its own for as long as the person is asked.
    vulti_fill_tell(h, 0, 0, S("")); vulti_fill_forget(vulti_fill_run(vulti_fill_work(h))); CHECK(count(holds) == 1);
    // A panel that stays up dates its file again, so that it is not taken for a dead one's.
    DIR *d = opendir(holds); struct dirent *x; char one[700] = {0}; while (d && (x = readdir(d))) if (x->d_name[0] != '.') snprintf(one, sizeof one, "%s/%s", holds, x->d_name);
    if (d) closedir(d);
    const struct timeval old[2] = {{time(0) - 40, 0}, {time(0) - 40, 0}}; struct stat st;
    CHECK(utimes(one, old) == 0); vulti_fill_tell(h, 0, 0, S("")); CHECK(stat(one, &st) == 0 && time(0) - st.st_mtime < 5);
    vulti_fill_close(h); CHECK(count(holds) == 0);

    // The panel's colour is the vault's as the app shows it: red for the first, or what the person chose; it is a warning's too, but for gold. With no vault, none.
    char group[400], home[440], bin[440]; snprintf(group, sizeof group, "%s/coloured", at); mkdir(group, 0700); snprintf(home, sizeof home, "%s/homes", group); mkdir(home, 0700);
    snprintf(home, sizeof home, "%s/homes/0", group); mkdir(home, 0700); snprintf(bin, sizeof bin, "%s/homes/0/vault.bin", group); FILE *v = fopen(bin, "w"); fputs("x", v); fclose(v);
    snprintf(home, sizeof home, "%s/homes/0/home.json", group);
    const struct { const char *said; int64_t want; } tints[] = {{0, 0x1A93830EEBAB7}, {"{\"colour\":\"violet\"}", 0x1753EC9D2BEF0}, {"{\"colour\":\"gold\"}", 0x7D581DE9C088}, {"{\"colour\":\"mauve\"}", 0x1A93830EEBAB7}, {"[]", 0x1A93830EEBAB7}};
    for (size_t k = 0; k < sizeof tints / sizeof *tints; k++) {
        if (tints[k].said) { FILE *f = fopen(home, "w"); fputs(tints[k].said, f); fclose(f); }
        CHECK(vulti_fill_tint(S(group)) == tints[k].want);
    }
    remove(home);
    CHECK(vulti_fill_tint(0, 0) == -1); put("nokey", ""); CHECK(vulti_fill_tint(S(group)) == -1); gone("nokey");

    printf("%d of %d checks\n", checks - wrong, checks);
    return wrong != 0;
}

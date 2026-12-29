// The iPhone's share sheet and "save this password", called as Panel.m calls them, on Linux over fill_stand.blood and its made-up vault. What is asked of the
// person, what is found, kept, copied and refused; and after all of it that no password is left in this process. Prints what went wrong; the last line counts.
#include "vulti_fill.h"
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/resource.h>
#include <unistd.h>

enum { TYPE = 1, SEARCH, PICK, SAVE = 7, CANCEL, GET = 20, ADD, REVEAL, GENERATE, CHANGE, COPY, DONE };
enum { ENDED = 1, WORK = 2, HERE = 8, TICKS = 16 };
static int checks, wrong;
static char at[256], folder[300];
#define CHECK(yes) do { checks++; if (!(yes)) { wrong++; printf("line %d: %s\n", __LINE__, #yes); } } while (0)
#define S(s) (const uint8_t *)(s), strlen(s)

static void put(const char *name) { char p[400]; snprintf(p, sizeof p, "%s/%s", at, name); FILE *f = fopen(p, "w"); if (f) fclose(f); }
static void gone(const char *name) { char p[400]; snprintf(p, sizeof p, "%s/%s", at, name); unlink(p); }
static int there(const char *name) { char p[400]; snprintf(p, sizeof p, "%s/%s", at, name); return access(p, F_OK) == 0; }
/// What was asked since the last time.
static const char *asked(void) {
    static char b[65536]; char p[400]; snprintf(p, sizeof p, "%s/log", at);
    FILE *f = fopen(p, "r"); size_t n = f ? fread(b, 1, sizeof b - 1, f) : 0; b[n] = 0; if (f) fclose(f); unlink(p); return b;
}
static void *run(void *w) { return (void *)(uintptr_t)vulti_sheet_run((uint64_t)(uintptr_t)w); }
static void *run_fill(void *w) { return (void *)(uintptr_t)vulti_fill_run((uint64_t)(uintptr_t)w); }
static int64_t go(uint64_t h, int64_t s) {
    for (int i = 0; i < 4 && (s & WORK); i++) {
        pthread_t t; void *g = 0; uint64_t w = vulti_sheet_work(h);
        pthread_create(&t, 0, run, (void *)(uintptr_t)w); pthread_join(t, &g);
        s = vulti_sheet_land(h, (uint64_t)(uintptr_t)g);
    }
    return s;
}
static int64_t tell(uint64_t h, int what, uint64_t i, const char *text) { return go(h, vulti_sheet_tell(h, what, i, S(text))); }
static uint8_t seen[65536];
static const char *panel(uint64_t h) {
    int64_t n = vulti_sheet_panel(h, seen, 0);
    if (n <= 0 || n >= (int64_t)sizeof seen || vulti_sheet_panel(h, seen, (size_t)n) != n) return "";
    seen[n] = 0; return (char *)seen;
}
static int says(uint64_t h, const char *t) { int y = strstr(panel(h), t) != 0; explicit_bzero(seen, sizeof seen); return y; }
/// 1: what Copy gives is `want`. "-": it gives nothing.
static int copies(uint64_t h, uint64_t i, const char *want) {
    uint8_t b[256]; int64_t n = vulti_sheet_value(h, i, b, sizeof b - 1);
    int y = n < 1 ? !strcmp(want, "-") : (b[n - 1] = 0, !strcmp((char *)b, want));
    explicit_bzero(b, sizeof b); return y;
}
static uint64_t shared(const char *address) { uint64_t h = vulti_sheet_share(S(address), S(folder), S("en"), S("{}")); CHECK(h != 0); tell(h, 0, 0, ""); return h; }

/// "Zip-12-red-lane", every byte one higher.
#define SECRET "[jq.23.sfe.mbof"
#define LONG "bncfs.mbnq.opsui.cbol.jo.b.wfsz.mpoh.qbttxpse.45"

/// How often a text stands in what this process may write to. It is given with every byte one higher, so that it does not find itself.
static int left(const char *higher) {
    size_t n = strlen(higher); int found = 0;
    FILE *maps = fopen("/proc/self/maps", "r"), *mem = fopen("/proc/self/mem", "r"); char line[512];
    static uint8_t page[1 << 16];
    if (mem) setvbuf(mem, 0, _IONBF, 0);
    while (maps && mem && fgets(line, sizeof line, maps)) {
        unsigned long a, b; char how[8];
        if (sscanf(line, "%lx-%lx %7s", &a, &b, how) != 3 || how[1] != 'w') continue;
        for (unsigned long p = a; p < b; p += sizeof page - 64) {
            size_t k = b - p < sizeof page ? b - p : sizeof page;
            if ((uintptr_t)page < p + k && p < (uintptr_t)page + sizeof page) continue;
            if (fseek(mem, (long)p, SEEK_SET) || (k = fread(page, 1, k, mem)) < n) continue;
            for (size_t i = 0; i + n <= k; i++) { size_t j = 0; while (j < n && page[i + j] == (uint8_t)(higher[j] - 1)) j++; found += j == n; }
        }
    }
    if (maps) fclose(maps); if (mem) fclose(mem); explicit_bzero(page, sizeof page); return found;
}
/// `higher` as it is meant, for one call.
static int64_t type_secret(uint64_t h, uint64_t i, const char *higher) {
    char b[64]; size_t n = strlen(higher); for (size_t k = 0; k < n; k++) b[k] = (char)(higher[k] - 1);
    int64_t s = vulti_sheet_tell(h, TYPE, i, (uint8_t *)b, n); explicit_bzero(b, sizeof b); return s;
}

/// A password typed, saved, found, filled by AutoFill, and typed again without a save: while it is shown it is found in memory, so that finding nothing after each
/// says something. `look`: what is searched for. The freed block of a short one loses its first 16 bytes, so only the long one, by its end, shows a block that was
/// not wiped; and only the short one lies in the value itself, where a copy is easily forgotten.
static void leaves(const char *site, const char *higher, const char *look) {
    char address[64], add[64], get[64]; int n;
    snprintf(address, sizeof address, "https://%s/", site); snprintf(add, sizeof add, "person Add %s\ndone\n", site); snprintf(get, sizeof get, "person Get %s\ndone\n", site); asked();
#define NOWHERE(after) do { n = left(look); CHECK(n == 0); if (n) printf("%s: the password is in memory %d times after %s\n", site, n, after); } while (0)
    uint64_t h = shared(address); tell(h, ADD, 0, ""); tell(h, TYPE, 2, "kim"); type_secret(h, 3, higher); CHECK(left(look) > 0);
    tell(h, REVEAL, 0, ""); panel(h); explicit_bzero(seen, sizeof seen);
    CHECK(tell(h, SAVE, 0, "") == HERE && !strcmp(asked(), add) && copies(h, 0, "kim") && left(look) > 0); vulti_sheet_close(h); NOWHERE("a save");
    h = shared(address); CHECK(tell(h, GET, 0, "") == HERE && !strcmp(asked(), get) && copies(h, 0, "kim") && left(look) > 0); vulti_sheet_close(h); NOWHERE("a Get");
    h = vulti_fill_open(1, S(site), 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, S(folder), S("en"), S("{}")); vulti_fill_tell(h, 0, 0, S(""));
    pthread_t t; void *got = 0; pthread_create(&t, 0, run_fill, (void *)(uintptr_t)vulti_fill_work(h)); pthread_join(t, &got);
    CHECK(vulti_fill_land(h, (uint64_t)(uintptr_t)got) == (HERE | ENDED)); uint64_t e = vulti_fill_end(h);
    CHECK(vulti_fill_part(e, 0, 0, 0) == 5 && left(look) > 0); vulti_fill_forget(e); vulti_fill_close(h); NOWHERE("AutoFill");
    h = shared(address); tell(h, ADD, 0, ""); type_secret(h, 3, higher); CHECK(left(look) > 0); tell(h, CANCEL, 0, ""); vulti_sheet_close(h); NOWHERE("a cancel");
    h = shared(address); tell(h, ADD, 0, ""); type_secret(h, 3, higher); tell(h, SAVE, 0, ""); vulti_sheet_close(h); h = shared(address); tell(h, GET, 0, ""); tell(h, CHANGE, 0, ""); vulti_sheet_close(h); NOWHERE("a change of site"); asked();
}

int main(void) {
    alarm(120); snprintf(at, sizeof at, "%s", getenv("VULTI_STAND") ? getenv("VULTI_STAND") : "/nowhere"); snprintf(folder, sizeof folder, "%s/group", at);
    int64_t stocked = vulti_fill_stock(); CHECK(stocked == HERE);
    if (stocked != HERE) { printf("%s%s", vulti_fill_last_trap_msg() ? vulti_fill_last_trap_msg() : "", asked()); return 1; }
    asked();

    // The page's own site with one login: one check, shown to copy from, and the password only when it is asked for.
    uint64_t h = shared("https://only.example/login?token=abc#x");
    CHECK(says(h, "\"value\":\"only.example\"") && says(h, "\"text\":\"New login\"") && !says(h, "token") && !*asked());
    CHECK(tell(h, GET, 0, "") == HERE && !strcmp(asked(), "person Get only.example\ndone\n"));
    CHECK(says(h, "\"two\":\"eve\"") && !says(h, "pass three") && says(h, "••••") && copies(h, 0, "eve") && copies(h, 1, "pass three") && copies(h, 2, "-") && copies(h, 3, "-"));
    CHECK(tell(h, REVEAL, 0, "") == HERE && says(h, "\"two\":\"pass three\"") && tell(h, REVEAL, 0, "") == HERE && !says(h, "pass three"));
    CHECK(tell(h, COPY, 1, "") == HERE && says(h, "Password copied. It leaves the clipboard after a minute."));
    uint8_t little[4] = {9, 9, 9, 9};
    CHECK(vulti_sheet_value(h, 1, little, 4) == 11 && little[0] == 9);
    CHECK(vulti_sheet_over(h) == 0 && tell(h, DONE, 0, "") == (HERE | ENDED) && vulti_sheet_over(h) == 1 && !there("group/main/codes-out.json"));
    CHECK(vulti_sheet_close(h) == HERE && vulti_sheet_close(h) == -1 && vulti_sheet_tell(h, DONE, 0, S("")) == -1 && vulti_sheet_panel(h, little, 4) == -1 && vulti_sheet_value(h, 1, little, 4) == -1 && vulti_sheet_over(h) == -1);

    // Two: the person picks. Then the site is changed: nothing is looked up until Get, and what was searched for is never shown at once.
    h = shared("https://www.bank.com/"); asked();
    CHECK(tell(h, GET, 0, "") == HERE && says(h, "\"text\":\"ada\"") && says(h, "\"text\":\"bob\"") && !says(h, "pass ") && copies(h, 1, "-"));
    CHECK(tell(h, PICK, 9, "") == HERE && says(h, "\"text\":\"ada\"") && tell(h, PICK, 1, "") == HERE && copies(h, 1, "pass two")); asked();
    CHECK(tell(h, CHANGE, 0, "") == HERE && !*asked() && copies(h, 1, "-") && says(h, "\"two\":\"Get\"") && !says(h, "bob"));
    CHECK(tell(h, TYPE, 0, "only") == HERE && tell(h, SEARCH, 0, "") == HERE && !strcmp(asked(), "person Get only\ndone\n") && says(h, "\"text\":\"eve\"") && copies(h, 1, "-"));
    CHECK(tell(h, PICK, 0, "") == HERE && copies(h, 1, "pass three") && tell(h, CANCEL, 0, "") == (HERE | ENDED)); vulti_sheet_close(h);
    h = shared("https://bank.com/"); CHECK(tell(h, TYPE, 0, " only ") == HERE && tell(h, GET, 0, "") == HERE && says(h, "\"text\":\"eve\"") && copies(h, 1, "-")); vulti_sheet_close(h);

    // Another site of a like name: with the warning, and not at once.
    h = shared("https://only.test/"); CHECK(tell(h, GET, 0, "") == HERE && says(h, "Saved for other sites named like only.test.") && says(h, "\"text\":\"eve\"") && copies(h, 1, "-")); vulti_sheet_close(h);
    // A no at the check leaves it as it was.
    h = shared("https://only.example/"); put("no"); CHECK(tell(h, GET, 0, "") == HERE && says(h, "\"two\":\"Get\"") && copies(h, 1, "-")); gone("no");
    CHECK(tell(h, SEARCH, 0, "") == HERE && says(h, "\"text\":\"eve\"")); vulti_sheet_close(h);

    // A code, which ticks; and one that needs another device, of which nothing is shown and nothing is sent.
    h = shared("https://otp.example/"); CHECK(tell(h, GET, 0, "") == (HERE | TICKS) && says(h, "One-time code"));
    uint8_t code[16]; CHECK(vulti_sheet_value(h, 2, code, 16) == 7 && code[0] >= '0' && code[0] <= '9'); vulti_sheet_close(h);
    h = shared("https://half.example/"); CHECK((tell(h, GET, 0, "") & HERE) && copies(h, 1, "pass five") && copies(h, 2, "-") && says(h, "\"two\":\"—\"") && !there("group/codes-out.json")); vulti_sheet_close(h); asked();

    // A new login for the page. The address goes with it without its query; nothing is kept without a password, nor after a no.
    h = shared("https://new.example/account/login?token=abc");
    CHECK(tell(h, ADD, 0, "") == HERE && says(h, "\"value\":\"https://new.example/account/login\"") && !says(h, "token") && says(h, "\"what\":7,\"i\":0,\"off\":true"));
    CHECK(tell(h, SAVE, 0, "") == HERE && !*asked() && tell(h, TYPE, 2, "kim") == HERE && type_secret(h, 3, SECRET) == HERE && !says(h, "\"what\":7,\"i\":0,\"off\":true"));
    CHECK(says(h, "\"sign\":\"secret\"") && tell(h, REVEAL, 0, "") == HERE && says(h, "\"sign\":\"shown\""));
    // Drop save work before the worker starts. It can neither run later nor
    // prompt twice, and the original form remains available for a retry.
    CHECK((vulti_sheet_tell(h, SAVE, 0, S("")) & WORK) != 0);
    uint64_t abandoned = vulti_sheet_work(h);
    CHECK(abandoned != 0 && vulti_sheet_work(h) == 0);
    CHECK(vulti_sheet_forget(abandoned) == HERE && vulti_sheet_forget(abandoned) == -1);
    CHECK(vulti_sheet_run(abandoned) == 0 && vulti_sheet_land(h, 0) == HERE && !*asked());
    CHECK(says(h, "\"value\":\"kim\"") && !says(h, "Saved."));
    put("no"); CHECK(tell(h, SAVE, 0, "") == HERE && !strcmp(asked(), "person Add new.example\n") && says(h, "\"value\":\"kim\"") && !says(h, "Saved.")); gone("no");
    CHECK(tell(h, SAVE, 0, "") == HERE && !strcmp(asked(), "person Add new.example\ndone\n") && says(h, "Saved. Joins the vault at next unlock.") && copies(h, 0, "kim") && !says(h, "pencil"));
    CHECK(tell(h, CHANGE, 0, "") == HERE && copies(h, 0, "kim")); vulti_sheet_close(h);
    // Get finds it at once. Its page is not that of a site the person typed.
    h = shared("https://new.example/"); CHECK(tell(h, GET, 0, "") == HERE && copies(h, 0, "kim")); vulti_sheet_close(h);
    h = shared("https://new.example/login"); tell(h, TYPE, 0, "other.example"); CHECK(tell(h, ADD, 0, "") == HERE && says(h, "\"value\":\"other.example\"") && !says(h, "new.example")); asked();
    // A generated one is shown, and another each time.
    CHECK(tell(h, GENERATE, 0, "") == HERE); char one[512]; snprintf(one, sizeof one, "%.500s", strstr(panel(h), "\"i\":3") ? strstr((char *)seen, "\"text\":\"Password\"") : "");
    CHECK(strlen(one) > 60 && strstr(one, "\"sign\":\"shown\"") && tell(h, GENERATE, 0, "") == HERE && !strstr(panel(h), one)); explicit_bzero(one, sizeof one); explicit_bzero(seen, sizeof seen); vulti_sheet_close(h);

    // Not a web address: nothing to press but Cancel.
    const char *none[] = {"", "ftp://only.example/", "only.example", "https://", "mailto:a@only.example", "file:///etc/hosts"};
    for (size_t k = 0; k < sizeof none / sizeof *none; k++) { h = shared(none[k]); CHECK(says(h, "Vulti works with a web page's address.") && tell(h, GET, 0, "") == HERE && tell(h, ADD, 0, "") == HERE && !*asked() && says(h, "web page's")); vulti_sheet_close(h); }

    // What iOS asks to save. A page's address is the login page; an app's domain is not.
    h = vulti_sheet_save(S("https://save.example/signup?q=1"), 1, S("ann"), S("made up 1"), S(folder), S("en"), S("{}"));
    CHECK(tell(h, 0, 0, "") == HERE && says(h, "\"value\":\"save.example\"") && says(h, "https://save.example/signup\"") && says(h, "\"value\":\"ann\"") && !*asked());
    CHECK(tell(h, SAVE, 0, "") == (HERE | ENDED) && vulti_sheet_over(h) == 2 && !strcmp(asked(), "person Add save.example\ndone\n")); vulti_sheet_close(h);
    h = shared("https://save.example/"); CHECK(tell(h, GET, 0, "") == HERE && copies(h, 0, "ann") && copies(h, 1, "made up 1")); vulti_sheet_close(h);
    h = vulti_sheet_save(S("app.example"), 0, S("ann"), S("x"), S(folder), S("en"), S("{}")); tell(h, 0, 0, ""); CHECK(says(h, "\"text\":\"Login page (optional)\",\"sign\"") && tell(h, CANCEL, 0, "") == (HERE | ENDED) && vulti_sheet_over(h) == 1); vulti_sheet_close(h);
    h = vulti_sheet_save(S("a b"), 0, S("ann"), S("x"), S(folder), S("en"), S("{}")); tell(h, 0, 0, ""); asked(); CHECK(!(tell(h, SAVE, 0, "") & ENDED) && says(h, "Not a site") && !*asked()); vulti_sheet_close(h);

    // No key, or no folder: that there is no vault. Nobody is asked and nothing is kept.
    put("nokey"); h = shared("https://only.example/"); CHECK(says(h, "No vault on this device") && tell(h, GET, 0, "") == HERE && tell(h, ADD, 0, "") == HERE && says(h, "No vault"));
    vulti_sheet_close(h); h = vulti_sheet_save(S("k.example"), 0, S("a"), S("x"), S(folder), S("en"), S("{}")); tell(h, 0, 0, ""); CHECK(tell(h, SAVE, 0, "") == HERE && says(h, "No vault on this device") && !*asked()); vulti_sheet_close(h); gone("nokey");
    h = vulti_sheet_share(S("https://only.example/"), 0, 0, S("de"), S("{\"Cancel\":\"Abbrechen\"}")); tell(h, 0, 0, ""); CHECK(says(h, "No vault on this device") && says(h, "Abbrechen")); vulti_sheet_close(h);

    // The sheet goes while the work runs; work that came to nothing; numbers that are none.
    h = shared("https://bank.com/"); vulti_sheet_tell(h, GET, 0, S("")); uint64_t w = vulti_sheet_work(h); vulti_sheet_close(h);
    uint64_t g = vulti_sheet_run(w); CHECK(g != 0 && vulti_sheet_land(h, g) == -1 && vulti_sheet_forget(g) == -1 && vulti_sheet_run(w) == 0);
    h = shared("https://bank.com/"); vulti_sheet_tell(h, GET, 0, S("")); CHECK(vulti_sheet_forget(vulti_sheet_work(h)) == HERE && vulti_sheet_land(h, 0) == HERE && !says(h, "ada") && tell(h, SEARCH, 0, "") == HERE && says(h, "ada")); vulti_sheet_close(h);
    for (uint64_t x = 0; x < 3; x++) CHECK(vulti_sheet_close(x * 0x100000001ull) == -1 && vulti_sheet_forget(x) == -1 && vulti_sheet_run(x) == 0 && vulti_sheet_work(x) == 0 && vulti_sheet_land(x, 0) == -1);

    leaves("short.example", SECRET, SECRET); leaves("long.example", LONG, &LONG[24]);

    // One limit with AutoFill's: site after site, and then nobody is asked any more.
    int tries = 0; h = shared("https://nothing0.example/");
    for (; tries < 200; tries++) { char q[40]; snprintf(q, sizeof q, "nothing%d", tries); if (!tries) tell(h, GET, 0, ""); tell(h, TYPE, 0, q); tell(h, SEARCH, 0, ""); if (says(h, "Too many tries")) break; }
    asked(); CHECK(tries < 200 && tell(h, SEARCH, 0, "") == HERE && !*asked()); vulti_sheet_close(h);

    struct rusage u; getrusage(RUSAGE_SELF, &u);
    printf("%d of %d checks; the limit after %d tries; at most %ld kB of memory\n", checks - wrong, checks, tries, u.ru_maxrss);
    return wrong != 0;
}

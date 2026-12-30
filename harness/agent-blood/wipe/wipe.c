/* What is left in memory of the passwords the desktop agent handled: a program
 * of its own with the Blood library, a vault of one login and one step after
 * the other. Every secret is made at run time and kept masked here, and goes
 * into Blood's own memory unmasked only there. Where Blood is to hold one, the
 * scan must find it, or it proves nothing. */
#include "vb_scan.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

int32_t vb_desk_run(void);

#define N 40
enum { OLD, NEW, PAST, CODE, SECRETS };
static uint8_t secret[SECRETS][N];

/* ---- answers, masked, field by field */
static uint8_t answer[1 << 16];
static size_t len, begun;
static void byte(uint8_t b) { answer[len++] = b ^ VB_MASK; }
static void head(uint32_t n) { for (int i = 24; i >= 0; i -= 8) byte(n >> i); }
static void put(const char *s) { head((uint32_t)strlen(s)); while (*s) byte(*s++); }
static void put_secret(int k) { head(N); for (int i = 0; i < N; i++) answer[len++] = secret[k][i]; }
static void inside(void) { begun = len; head(0); }
static void inside_ends(void) {
    size_t at = len, n = len - begun - 4;
    len = begun;
    head((uint32_t)n);
    len = at;
}

/* ---- the vault: one login, one pending save while there is one */
static int waiting, in_vault = OLD, retired, ids;

static void vault(void) {
    const char *l[] = {"shop", "shop.test", "me", "", "", "pc", "", "", ""};
    put("ok"), put("1"), put("v"), put("1");
    for (int i = 0; i < 9; i++) put(l[i]);
    put(retired ? "9" : "0"), put("1000"), put("0"), put(waiting ? "1" : "0");
    if (!waiting) return;
    put("record-1"), put("shop.test"), put("me"), put("ap"), put("1000"), put("1"), put("shop");
}

/* ---- the steps */
#define TOOL(name, args) "{\"id\":1,\"method\":\"tools/call\",\"params\":{\"name\":\"vulti_" name "\",\"arguments\":{" args "}}}"
enum { NONE, FOUND };
static struct step { const char *what, *op, *arg; int look; /* after it */ int with; } steps[] = {
    {"start", "new", "0", NONE, 0},
    {"asks for access", "message", TOOL("request_access", "\"reason\":\"x\""), NONE, 0},
    {"access given", "answer", "access", NONE, 0},
    {"a rotation begins, the password is asked for", "message", TOOL("start_rotation", "\"login_id\":\"shop\""), FOUND, 0},
    {"a new password, to be proposed", "answer", "password", FOUND, 0},
    {"the rotation is open", "answer", "vault", FOUND, 0},
    {"armed for the change", "message", TOOL("arm_fill", "\"rotation_id\":\"id-2\",\"form\":\"change\""), FOUND, 0},
    {"the page got it", "page", "shop.test", FOUND, 0},
    {"the vault locks", "locked", "", NONE, 0},
    {"the access ends", "end", "", NONE, 0},
    {"access again", "message", TOOL("request_access", "\"reason\":\"x\""), NONE, 0},
    {"given", "answer", "access", NONE, 0},
    {"a sign-in check with the pending password", "message", TOOL("check_signin", "\"login_id\":\"shop\",\"pending\":true"), FOUND, 0},
    {"the page got it, and a code", "page", "shop.test", FOUND, 0},
    {"another check takes its place, an earlier password", "message", TOOL("check_signin", "\"login_id\":\"shop\",\"password_index\":1"), FOUND, 0},
    {"access ends", "message", TOOL("end_session", ""), NONE, 0},
    {"access once more", "message", TOOL("request_access", "\"reason\":\"x\""), NONE, 0},
    {"given", "answer", "access", NONE, 0},
    {"a rotation, given up while the password is made", "message", TOOL("start_rotation", "\"login_id\":\"shop\""), FOUND, 0},
    {"given up", "give_up", "", NONE, 0},
    {"converted into a note", "message", TOOL("convert", "\"login_id\":\"shop\",\"type\":\"Secure note\""), NONE, 0},
};
static int at = -1, bad, waits;

static void look(void) {
    struct step *s = &steps[at];
    int off, on;
    vb_scan(vb_match_needles, &off, &on);
    int ok = s->look == FOUND ? off + on > 0 : off + on == 0;
    bad += !ok;
    printf("%-52s %5d in memory, %4d on the stack%s\n", s->what, off, on, ok ? "" : "  <- WRONG");
}

/* Like `s`: a field of the request. */
static int is(const uint8_t *p, const char *s) { return p[3] == strlen(s) && !memcmp(p + 4, s, p[3]); }
static const uint8_t *after(const uint8_t *p) { return p + 4 + ((uint32_t)p[2] << 8 | p[3]) + ((uint32_t)p[1] << 16); }
static int is_secret(const uint8_t *p, int k) {
    if (p[3] != N) return 0;
    for (int i = 0; i < N; i++) if ((p[4 + i] ^ VB_MASK) != secret[k][i]) return 0;
    return 1;
}

static void next(const uint8_t *did) {
    if (at >= 0) look();
    if (is(did, "waits")) waits = 1 + waits;
    if (++at == sizeof steps / sizeof *steps) { put("stop"); return; }
    struct step *s = &steps[at];
    char n[12];
    snprintf(n, sizeof n, "%d", waits);
    put(s->op);
    if (!strcmp(s->op, "answer")) {
        put(n), inside();
        if (!strcmp(s->arg, "access")) put("ok"), put("30"), put("shop");
        else if (!strcmp(s->arg, "password")) put("ok"), put_secret(NEW);
        else waiting = 1, vault();
        inside_ends();
    } else if (!strcmp(s->op, "give_up")) put(n);
    else put(s->arg);
    put("1700000000000");
}

int64_t vh_agent_call(const uint8_t *p, uint64_t n) {
    (void)n;
    const uint8_t *a = after(p), *b;
    len = 0;
    if (is(p, "desk.next")) next(n > 13 ? a : (const uint8_t *)"\0\0\0\0");
    else if (is(p, "read")) vault();
    else if (is(p, "password")) b = after(a), put("ok"), put_secret(is(b, "0") ? in_vault : PAST);
    else if (is(p, "pending_password")) put("ok"), put_secret(NEW);
    else if (is(p, "pending_same")) { put("ok"); if (is_secret(after(a), NEW)) put("1"); }
    else if (is(p, "code")) put("ok"), put_secret(CODE);
    else if (is(p, "health")) put("ok"), put("");
    else if (is(p, "save")) put("ok"), retired = 1;
    else if (is(p, "resolve")) put("ok"), waiting = 0;
    else if (is(p, "random")) { char s[12]; snprintf(s, sizeof s, "id-%d", ++ids); put("ok"), put(s); }
    else if (is(p, "site") || is(p, "page_site") || is(p, "clean")) {
        put("ok"), head(a[3]);
        for (int i = 0; i < a[3]; i++) byte(a[4 + i]);
    } else put("ok");
    return (int64_t)len;
}

void vh_agent_take(uint8_t *out, uint64_t cap) {
    if (len > cap) abort();
    for (size_t i = 0; i < len; i++) out[i] = answer[i] ^ VB_MASK;
}

int main(void) {
    for (int k = 0; k < SECRETS; k++) {
        for (int i = 0; i < N; i++) secret[k][i] = (uint8_t)("ABCDEFGHJKLMNPQRSTUVWXYZabcdefghjkmnpqrstuvwxyz23456789"[arc4random_uniform(55)] ^ VB_MASK);
        vb_needles_of_masked(secret[k], N);
    }
    if (vb_desk_run() != 1) { puts("a trap"); return 1; }
    int off, on;
    vb_scan(vb_match_needles, &off, &on);
    bad += off + on > 0;
    printf("%-52s %5d in memory, %4d on the stack\n%d wrong\n", "closed", off, on, bad);
    return bad > 0;
}

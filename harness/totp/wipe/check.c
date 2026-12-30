/* check LIBVB_TOTP: every call of ../../../seam/totp.h with a made-up secret,
 * each in a process of its own, and what is left of the secret after it:
 *   heap   places in writable memory that hold it (Blood keeps freed memory
 *          in a pool of its own, so this is where a copy would be)
 *   freed  blocks given to libc's free with it inside (watch.c counts)
 *   stack  places on the stack that hold it: told, not counted as a failure,
 *          as neither language says what stays there
 * The first calls are none ("nothing") and a control that leaves a copy on
 * purpose, which must be seen.
 * Exit 1 if heap or freed is not 0 for a call, or the control is missed. */
#include "../../../seam/totp.h"
#include <dlfcn.h>
#include "vb_scan.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/wait.h>
#include <unistd.h>

extern unsigned char watch_needles[128][8];
extern int watch_count, watch_on, watch_found;

static unsigned char upper(unsigned char b) { return b >= 'a' && b <= 'z' ? b - 32 : b; }

static void needle(const char *p) {
    for (int k = 0; k < 8; k++) watch_needles[watch_count][k] = upper((unsigned char)p[k]);
    watch_count++;
}

/* Every eight bytes in a row of the 32 letters of a stored code's secret, and
 * of the 20 bytes they stand for: the pool writes over the start of a block it
 * takes back, so the first eight alone would miss most of what is left. */
static void needles_of(const char *json) {
    const char *t = strstr(json, "\"secret\":\"") + 10;
    unsigned long long bits = 0;
    char bytes[20];
    int held = 0, n = 0;
    for (int i = 0; i < 32; i++) {
        bits = (bits << 5) | (unsigned)(t[i] >= 'A' ? t[i] - 'A' : t[i] - '2' + 26);
        held += 5;
        if (held >= 8) bytes[n++] = (char)(bits >> (held -= 8));
    }
    for (int i = 0; i + 8 <= 32; i++) needle(t + i);
    for (int i = 0; i + 8 <= 20; i++) needle(bytes + i);
}

#define U(s) (const uint8_t *)(s), strlen(s)

/* This program's own buffers, which may hold the secret. */
static struct {
    uint8_t out[8192], key[32];
    char p1[8192], p2[8192], link[512];
} own = {.key = {7}};

static int hits(const unsigned char *p, size_t n) {
    int found = 0;
    static unsigned char first[256];
    static int filled;
    for (; filled < watch_count; filled++) first[watch_needles[filled][0]] = 1;
    for (size_t i = 0; i + 8 <= n; i++) {
        if (!first[upper(p[i])]) continue;
        const unsigned char *at = p + i;
        if (at >= (unsigned char *)&own && at < (unsigned char *)(&own + 1)) continue;
        if (at >= &watch_needles[0][0] && at < &watch_needles[128][0]) continue;
        for (int k = 0; k < watch_count; k++) {
            int j = 0;
            while (j < 8 && upper(at[j]) == watch_needles[k][j]) j++;
            if (j == 8) {
                found++;
                break;
            }
        }
    }
    return found;
}

/* The control: a copy of the secret made and not wiped, in a live block, and
 * one freed. Both must be seen, or a clean result means nothing. */
static void *volatile planted;

static __attribute__((noinline)) int32_t plant(const char *secret) {
    char *kept = malloc(64), *gone = malloc(64);
    memcpy(kept, secret, 32);
    memcpy(gone, secret, 32);
    planted = kept;
    planted = gone;
    free(planted);
    planted = kept;
    return 2;
}

#define WATCH(name, call, want)                                                      \
    do {                                                                             \
        fflush(stdout);                                                              \
        pid_t child = fork();                                                        \
        if (child == 0) {                                                            \
            int heap = 0, stack = 0;                                                 \
            watch_on = 1;                                                            \
            int32_t r = (call);                                                      \
            watch_on = 0;                                                            \
            vb_regions(hits, &heap, &stack);                                       \
            printf("%-40s heap %d freed %d stack %d%s\n", name, heap, watch_found, stack, \
                   ((want) ? r > 1 : r < 2) ? "" : " UNEXPECTED RESULT");             \
            fflush(stdout);                                                          \
            _exit(heap || watch_found || !((want) ? r > 1 : r < 2));                 \
        }                                                                            \
        int status = 1;                                                              \
        if (child < 0 || waitpid(child, &status, 0) < 0 || status != 0) bad = 1;     \
    } while (0)

int main(int argc, char **argv) {
    int bad = 0;
    void *h = argc == 2 ? dlopen(argv[1], RTLD_NOW) : 0;
    if (!h) return fprintf(stderr, "check: no library\n"), 2;
#define F(n) __typeof__(&n) f_##n = (__typeof__(&n))dlsym(h, #n)
    F(vb_totp_code_at);
    F(vb_totp_parse_otpauth);
    F(vb_totp_from_secret);
    F(vb_totp_fixed_value);
    F(vb_totp_is_owner_marker);
    F(vb_totp_piece_for);
    F(vb_totp_join);

#define TEXT "KF2WS3DMG5DGU33SMQZFOYLYHFBHK3LQ"
#define STORED(alg) "{\"secret\":\"" TEXT "\",\"issuer\":\"Shop\",\"account\":\"bob\",\"digits\":6,\"period\":30,\"algorithm\":\"" alg "\"}"
    const char *whole = STORED("Sha1");
    needles_of(whole);
    needle("kf2w s3d");
    f_vb_totp_piece_for(U(whole), 1, own.key, 32, (uint8_t *)own.p1, sizeof own.p1);
    f_vb_totp_piece_for(U(whole), 2, own.key, 32, (uint8_t *)own.p2, sizeof own.p2);
    needles_of(own.p1);
    needles_of(own.p2);

    WATCH("nothing", 2, 1);
    {
        fflush(stdout);
        pid_t child = fork();
        if (child == 0) {
            int heap = 0, stack = 0;
            watch_on = 1;
            plant(TEXT);
            watch_on = 0;
            vb_regions(hits, &heap, &stack);
            int seen = heap > 0 && watch_found > 0;
            printf("control: a planted copy is %s (heap %d, freed %d)\n", seen ? "found" : "MISSED", heap, watch_found);
            fflush(stdout);
            _exit(!seen);
        }
        int status = 1;
        if (child < 0 || waitpid(child, &status, 0) < 0 || status != 0) bad = 1;
    }
    WATCH("code_at, SHA-1", f_vb_totp_code_at(U(whole), 59, own.out, sizeof own.out), 1);
    WATCH("code_at, SHA-256", f_vb_totp_code_at(U(STORED("Sha256")), 59, own.out, sizeof own.out), 1);
    WATCH("code_at, SHA-512", f_vb_totp_code_at(U(STORED("Sha512")), 59, own.out, sizeof own.out), 1);
    WATCH("code_at, a fixed value",
          f_vb_totp_code_at(U("{\"secret\":\"" TEXT "\",\"issuer\":\"\",\"account\":\"\",\"digits\":6,\"period\":30,\"fixed\":true}"), 59, own.out, sizeof own.out), 1);
    WATCH("a stored code with escapes in its secret",
          f_vb_totp_code_at(U("{\"secret\":\"KF2WS3DMG5DGU33SMQZFOYLYHFBHK3L\\u0051\",\"issuer\":\"\",\"account\":\"\",\"digits\":6,\"period\":30}"), 59, own.out, sizeof own.out), 1);
    WATCH("a stored code that does not read",
          f_vb_totp_code_at(U("{\"secret\":\"" TEXT "\",\"issuer\":\"\",\"account\":\"\",\"digits\":6,\"period\":-1}"), 59, own.out, sizeof own.out), 0);
    WATCH("a stored code, half a surrogate in it",
          f_vb_totp_code_at(U("{\"secret\":\"" TEXT "\",\"issuer\":\"\",\"account\":\"\",\"digits\":6,\"period\":30,\"x\":\"\\ud800\"}"), 59, own.out, sizeof own.out), 1);
    WATCH("is_owner_marker", f_vb_totp_is_owner_marker(U(whole), own.out, sizeof own.out), 0);
    WATCH("from_secret", f_vb_totp_from_secret(U("kf2w s3dmg5dgu33smqzfoylyhfbhk3lq="), U("Shop"), U("bob"), own.out, sizeof own.out), 1);
    WATCH("from_secret, a letter too many", f_vb_totp_from_secret(U(TEXT "-G"), U(""), U(""), own.out, sizeof own.out), 1);
    WATCH("from_secret, a wrong letter", f_vb_totp_from_secret(U(TEXT "8"), U(""), U(""), own.out, sizeof own.out), 0);
    snprintf(own.link, sizeof own.link, "otpauth://totp/Shop:bob?secret=%s&issuer=Shop", TEXT);
    WATCH("parse_otpauth", f_vb_totp_parse_otpauth(U(own.link), own.out, sizeof own.out), 1);
    snprintf(own.link, sizeof own.link, "otpauth://totp/Shop:bob?secret=%s&digits=9", TEXT);
    WATCH("parse_otpauth, a refused link", f_vb_totp_parse_otpauth(U(own.link), own.out, sizeof own.out) == 4, 0);
    /* The secret in the label too, which is read into a text of its own: the
     * answer keeps the account made of it, that text nobody. */
    snprintf(own.link, sizeof own.link, "otpauth://totp/Shop:%s?secret=JBSWY3DPEHPK3PXP", TEXT);
    WATCH("parse_otpauth, the secret in the label", f_vb_totp_parse_otpauth(U(own.link), own.out, sizeof own.out), 1);
    snprintf(own.link, sizeof own.link, "otpauth://totp/Shop:%s%%FF?secret=JBSWY3DPEHPK3PXP", TEXT);
    WATCH("parse_otpauth, a label not UTF-8", f_vb_totp_parse_otpauth(U(own.link), own.out, sizeof own.out), 1);
    snprintf(own.link, sizeof own.link, "otpauth://totp/Shop:bob?secret=%.16s", TEXT);
    WATCH("parse_otpauth, a secret of 16 letters", f_vb_totp_parse_otpauth(U(own.link), own.out, sizeof own.out), 1);
    snprintf(own.link, sizeof own.link, "otpauth://totp/Shop:bob?secret=%.16s&digits=9", TEXT);
    WATCH("parse_otpauth, the same refused", f_vb_totp_parse_otpauth(U(own.link), own.out, sizeof own.out) == 4, 0);
    snprintf(own.link, sizeof own.link, "otpauth://totp/Shop:bob?secret=%s&secret=%.16s", TEXT, TEXT);
    WATCH("parse_otpauth, the secret twice", f_vb_totp_parse_otpauth(U(own.link), own.out, sizeof own.out), 0);
    /* The link is long enough that no later block covers a copy of it. */
    snprintf(own.link, sizeof own.link, "otpauth://totp/Shop:bob?secret=JBSWY3DPEHPK3PXP&x=1&encoder=%s", TEXT);
    WATCH("parse_otpauth, refused at its last value", f_vb_totp_parse_otpauth(U(own.link), own.out, sizeof own.out) == 4, 0);
    /* Many escapes: the block it is read into is larger than its text. */
#define E10 "%%41%%41%%41%%41%%41%%41%%41%%41%%41%%41"
    snprintf(own.link, sizeof own.link, "otpauth://totp/Shop:bob?secret=JBSWY3DPEHPK3PXP&digits=9&x=%s%%FF" E10 E10 E10 E10, TEXT);
    WATCH("parse_otpauth, a value not UTF-8", f_vb_totp_parse_otpauth(U(own.link), own.out, sizeof own.out) == 4, 0);
    WATCH("fixed_value", f_vb_totp_fixed_value(U(" Quill7Fjord2Wax9Bump "), own.out, sizeof own.out), 1);
    WATCH("piece_for", f_vb_totp_piece_for(U(whole), 1, own.key, 32, own.out, sizeof own.out), 1);
    WATCH("join", f_vb_totp_join(U(own.p1), U(own.p2), own.out, sizeof own.out), 1);
    return bad;
}

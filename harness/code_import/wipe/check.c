/* check LIBVB_CODE_IMPORT: calls of ../../../seam/code_import.h with a made-up secret,
 * each in a process of its own, and what is left of the secret after it:
 *   heap   places in writable memory that hold it (Blood keeps freed memory
 *          in a pool of its own, so this is where a copy would be)
 *   freed  blocks given to libc's free with it inside (watch.c counts)
 *   stack  places on the stack that hold it: told, not counted as a failure,
 *          as neither language says what stays there
 * The first calls are none ("nothing") and a control that leaves a copy on
 * purpose, which must be seen.
 * Exit 1 if heap or freed is not 0 for a call, or the control is missed. */
#include "../../../seam/code_import.h"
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

/* Every eight bytes in a row of the 32 letters of a secret, and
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
    uint8_t out[8192];
    char in[2048], codes[256];
} own;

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

/* The seam's `list totp` with one code of the secret. */
static size_t one_code(char *p, const char *secret) {
    static const char tail[] = "\4\0\0\0Shop\3\0\0\0bob\6\36\0\0\0\0\0\0\0";
    memcpy(p, "\1\0\0\0\40\0\0\0", 8);
    memcpy(p + 8, secret, 32);
    memcpy(p + 40, tail, sizeof tail - 1);
    return 40 + sizeof tail - 1;
}

int main(int argc, char **argv) {
    int bad = 0;
    void *h = argc == 2 ? dlopen(argv[1], RTLD_NOW) : 0;
    if (!h) return fprintf(stderr, "check: no library\n"), 2;
#define F(n) __typeof__(&n) f_##n = (__typeof__(&n))dlsym(h, #n)
    F(vb_code_import_migration);
    F(vb_code_import_export);
    F(vb_code_import_plan);

#define TEXT "KF2WS3DMG5DGU33SMQZFOYLYHFBHK3LQ"
/* Its 20 bytes, in a transfer code: {secret, name "Shop:bob"}. */
#define DATA "CiAKFFF1aWxsN0Zqb3JkMldheDlCdW1wEghTaG9wOmJvYg"
    needles_of("\"secret\":\"" TEXT);
    needle("kf2w s3d");
    needle("F1aWxsN0");
    needle("Zqb3JkMl");
    needle("dheDlCdW");

#define EXPORT(name, text) \
    snprintf(own.in, sizeof own.in, "%s", text); \
    WATCH(name, f_vb_code_import_export(U(own.in), own.out, sizeof own.out), 1)
#define REFUSED(name, text) \
    snprintf(own.in, sizeof own.in, "%s", text); \
    WATCH(name, f_vb_code_import_export(U(own.in), own.out, sizeof own.out), 0)
#define AEGIS(secret, more) \
    "{\"header\":{},\"db\":{\"entries\":[{\"type\":\"totp\",\"name\":\"bob\",\"info\":{\"secret\":\"" secret "\",\"digits\":6" more "}}]}}"
#define LINK(rest) "otpauth://totp/Shop:bob?secret=" rest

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
    EXPORT("Aegis", AEGIS(TEXT, ""));
    EXPORT("Aegis, spaces", AEGIS("kf2w s3dm g5dg u33s mqzf oyly hfbh k3lq", ""));
    EXPORT("Aegis, \\u003d", AEGIS(TEXT "\\u003d", ""));
    EXPORT("Aegis, an escaped letter", AEGIS("KF2WS3DMG5DGU33SMQZFOYLYHFBHK3L\\u0051", ""));
    EXPORT("Aegis, 9 digits", AEGIS(TEXT, ",\"digits\":9"));
    EXPORT("2FAS", "{\"services\":[{\"name\":\"Shop\",\"secret\":\"" TEXT "\",\"otp\":{\"account\":\"bob\"}}]}");
    EXPORT("a link", LINK(TEXT));
    EXPORT("a link, escapes", LINK("%4b" "F2WS3DMG5DGU33SMQZFOYLYHFBHK3LQ%3D"));
    EXPORT("a link, 9 digits", LINK(TEXT "&digits=9"));
    EXPORT("a link, its secret twice", LINK(TEXT "&secret=" TEXT));
    EXPORT("a link, a wrong letter", LINK(TEXT "1"));
    EXPORT("a link, not UTF-8", LINK("%ff" TEXT));
    EXPORT("a link, its secret in the label", "otpauth://totp/Shop:bob&secret=" TEXT);
    EXPORT("a link, its secret in the issuer", "otpauth://totp/bob?issuer=Shop%26secret%3D" TEXT);
    EXPORT("a link, its secret as a name", "otpauth://totp/" TEXT ":bob?digits=9&secret=" TEXT);
    EXPORT("a link twice", LINK(TEXT) "\n" LINK(TEXT));
    EXPORT("a transfer code in a file", "otpauth-migration://offline?data=" DATA);
    REFUSED("Aegis, damaged after the secret", AEGIS(TEXT, "") "x");
    REFUSED("Aegis, half a surrogate", AEGIS(TEXT, ",\"x\":\"\\ud800\""));
    snprintf(own.in, sizeof own.in, "otpauth-migration://offline?data=%s%%3D%%3D", DATA);
    WATCH("a transfer code", f_vb_code_import_migration(U(own.in), own.out, sizeof own.out), 1);
    snprintf(own.in, sizeof own.in, "otpauth-migration://offline?data=%s%%3D%%3DA", DATA);
    WATCH("a transfer code, damaged", f_vb_code_import_migration(U(own.in), own.out, sizeof own.out), 0);

    snprintf(own.in, sizeof own.in, "[{\"id\":\"a\",\"host\":\"shop.com\",\"username\":\"\",\"password\":\"\",\"notes\":\"\",\"quick\":true,\"updated_at\":1,\"totp\":{\"secret\":\"%s\",\"issuer\":\"\",\"account\":\"\",\"digits\":6,\"period\":30}}]", TEXT);
    size_t n = one_code(own.codes, TEXT);
    static const uint8_t roots[] = "\1\0\0\0\1\10\0\0\0shop.com\1\0\0\0\0";
    WATCH("plan, already there", f_vb_code_import_plan(U(own.in), roots, sizeof roots - 1, (uint8_t *)own.codes, n, own.out, sizeof own.out), 1);
    return bad;
}

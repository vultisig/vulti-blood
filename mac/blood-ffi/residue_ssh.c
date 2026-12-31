/* What the SSH calls leave of their secrets in memory, and that nonces sign once.
 *
 *   residue_ssh <folder>          the folder residue_ssh.py made
 *   residue_ssh <folder> trap     with a library whose finish traps when it has the nonces:
 *                                 build.sh --edit '/^fn signed(/a\    assert data.len() == 12345' mac/ssh.blood
 *
 * A pattern is 16 bytes of one form of a secret, kept XORed with a mask. Prints
 * counts, never bytes. Exit 1 when a call answers otherwise than it must, or a
 * nonce is found where none may be; other copies are for the report. */
#include "vb_mac.h"
#include <pthread.h>
#include <stdatomic.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "residue_read.h"

enum { ROOM = 1 << 16, MOST = 192, CLOSED = -3 };
#define MASK 0x5C
#define MUST(x) do { if (!(x)) { printf("line %d: not as it must be\n", __LINE__); exit(1); } } while (0)
static uint8_t want[MOST][16]; static char what[MOST][40]; static int kinds;
int32_t vulti_blood_thread_enter(void); void vulti_blood_thread_leave(void);

/* In the place of the C library's: `drawn` of residue_ssh.py. */
static int which, dry; static unsigned long asked;
int getentropy(void *to, size_t n) {
    if (dry) return -1;
    uint8_t *p = to; for (size_t i = 0; i < n; i++) p[i] = (uint8_t)((which * 89 + 7 * i * i + 29 * i + 5) % 251);
    asked++; return 0;
}

static void wipe(void *p, size_t n) { volatile uint8_t *v = p; while (n--) *v++ = 0; }

/* Copies of nonces and of the bytes they are made of. */
static int look(const char *when) {
    static char line[512]; static int heap[MOST], stack[MOST]; int all = 0, nonces = 0;
    memset(heap, 0, sizeof heap); memset(stack, 0, sizeof stack);
    volatile int here; FILE *f = fopen("/proc/self/maps", "r");
    while (fgets(line, sizeof line, f)) {
        unsigned long a, b; char perm[8];
        if (sscanf(line, "%lx-%lx %7s", &a, &b, perm) != 3 || perm[0] != 'r' || perm[1] != 'w' || strstr(line, "[v")) continue;
        int is_stack = (unsigned long)&here >= a && (unsigned long)&here < b;
        for (Mem m = mem(a, b); mem_next(&m);) for (size_t j = 0; j < m.n; j++) for (int k = 0; k < kinds; k++) {
            const uint8_t *p = m.p + j, *q = m.q + j; (void)p;
            if ((q[0] ^ MASK) != want[k][0]) continue;
            int i = 1; while (i < 16 && (q[i] ^ MASK) == want[k][i]) i++;
            if (i == 16) (is_stack ? stack : heap)[k]++;
        }
    }
    fclose(f);
    printf("  %-40s", when);
    for (int k = 0; k < kinds; k++) if (heap[k] || stack[k]) {
        printf(" [%s: %d off the stack, %d on it]", what[k], heap[k], stack[k]); all += heap[k] + stack[k];
        if (strstr(what[k], "nonce") || strstr(what[k], "drawn")) nonces += heap[k] + stack[k];
    }
    puts(all ? "" : " nothing");
    return nonces;
}

static size_t file(const char *folder, const char *name, uint8_t *to) {
    char path[512]; snprintf(path, sizeof path, "%s/%s", folder, name);
    FILE *f = fopen(path, "rb"); if (!f) exit(2);
    setvbuf(f, NULL, _IONBF, 0); size_t n = fread(to, 1, ROOM, f); fclose(f); return n;
}

static uint8_t out[ROOM], one[ROOM], two[ROOM], own[100], data[200], answer[400];
static const uint8_t *ID = (const uint8_t *)"residue's key id";
static uint64_t number(int32_t n) { uint64_t h; MUST(n == 9 && !out[0]); memcpy(&h, out + 1, 8); return h; }
static size_t dlen, alen;
static uint32_t length(const uint8_t *p) { uint32_t n; memcpy(&n, p, 4); return n; }
static void end(uint64_t h) { MUST(vb_mac_object_end(h, out, ROOM) == 1); }
static int32_t finish(uint64_t s, size_t room) { return vb_mac_ssh_sign_session_finish(s, data, dlen, 2, answer, alen, out, room); }
static int refused(int32_t n) { return n == 5 + 49 && out[0] == 3; }         /* SignFailed's words */

/* A session of `a`, its draw `w`, and `b`'s answer to it. */
static uint64_t begin(uint64_t a, uint64_t b, int w, int whole) {
    uint8_t c[64]; which = w;
    uint64_t s = number(whole ? vb_mac_key_share_ssh_sign(a, ID, 16, out, ROOM) : vb_mac_ssh_share_sign(a, ID, 16, out, ROOM));
    MUST(vb_mac_ssh_sign_session_commitment(s, out, ROOM) == 68); memcpy(c, out + 4, 64);
    which = 77;
    MUST(vb_mac_key_share_ssh_cosign(b, ID, 16, data, dlen, 1, c, 64, out, ROOM) == 219 && !out[0]);
    alen = length(out + 1); memcpy(answer, out + 5, alen);
    return s;
}

static uint64_t raced; static atomic_int ready, won, lost, busy;
static void *race(void *x) {
    (void)x; uint8_t mine[100]; vulti_blood_thread_enter();
    atomic_fetch_add(&ready, 1); while (atomic_load(&ready) < 2) { }
    int32_t n;
    /* Refused as busy while the other has the session lent: asked again, as after a lock. */
    while ((n = vb_mac_ssh_sign_session_finish(raced, data, dlen, 2, answer, alen, mine, 100)) == CLOSED) atomic_fetch_add(&busy, 1);
    if (n == 88 && !mine[0]) atomic_fetch_add(&won, 1); else if (n == 54 && mine[0] == 3) atomic_fetch_add(&lost, 1);
    vulti_blood_thread_leave(); return NULL;
}

int main(int argc, char **argv) {
    char hex[64], path[512]; static uint8_t shared[ROOM], sealed[ROOM];
    setvbuf(stdout, NULL, _IONBF, 0);
    if (argc < 2) return 2;
    int trap = argc > 2;
    snprintf(path, sizeof path, "%s/patterns", argv[1]);
    FILE *f = fopen(path, "r"); if (!f) return 2;
    setvbuf(f, NULL, _IONBF, 0);
    while (kinds < MOST && fscanf(f, "%39s %63s", what[kinds], hex) == 2) {
        for (int i = 0; i < 16; i++) { unsigned v; sscanf(hex + 2 * i, "%2x", &v); want[kinds][i] = (uint8_t)v ^ MASK; }
        kinds++;
    }
    fclose(f); wipe(hex, sizeof hex);
    /* An SSHSIG of the kind "git". */
    static const uint8_t head[] = "SSHSIG\0\0\0\3git\0\0\0\0\0\0\0\6sha256\0\0\0\40"; memcpy(data, head, sizeof head - 1); memset(data + sizeof head - 1, 9, 32); dlen = sizeof head - 1 + 32;
    MUST(look("before anything") == 0);
    which = 1; uint8_t *planted = malloc(64); getentropy(planted, 64);
    MUST(look("control: a planted draw") > 0); wipe(planted, 64); free(planted);

    size_t len = file(argv[1], "one.json", one), len2 = file(argv[1], "two.json", two), olen = file(argv[1], "own", own);
    uint64_t a = number(vb_mac_key_share_from_bytes(one, len, out, ROOM)), b = number(vb_mac_key_share_from_bytes(two, len2, out, ROOM));
    wipe(one, ROOM); wipe(two, ROOM);
    look("two key shares, alive");
    MUST(vb_mac_key_share_ssh_public_key(a, ID, 16, out, ROOM) == 56);
    look("after sshPublicKey");

    uint64_t s = begin(a, b, 1, 1);
    MUST(look("a session, and co-signed") > 0);
    if (trap) {
        MUST(finish(s, ROOM) == 0);
        look("finish trapped");
        MUST(refused(finish(s, ROOM)));
        MUST(vb_mac_ssh_sign_session_commitment(s, out, ROOM) == 68); end(s);
        s = begin(a, b, 2, 1); end(s); end(a); end(b);
        puts("  after a trap: refused as used, the session answers and ends, the key share signs on");
        return 0;
    }
    /* Too small: nothing is taken, nothing given; then it signs, once. */
    unsigned long drew = asked; memset(out, 0xA5, 100);
    for (size_t room = 0; room < 88; room++) MUST(finish(s, room) == VB_TOO_SMALL);
    for (int i = 0; i < 100; i++) MUST(out[i] == 0xA5);
    MUST(asked == drew);
    MUST(look("88 finishes with too small a room") > 0);
    MUST(finish(s, 88) == 88 && !out[0]);
    MUST(look("signed") == 0);
    MUST(refused(finish(s, ROOM)));
    end(s);

    s = begin(a, b, 2, 1); answer[alen - 1] = 'x';
    MUST(finish(s, ROOM) > 0 && out[0] == 1);
    MUST(look("finish failed: no JSON") == 0);
    answer[alen - 1] = '}'; MUST(refused(finish(s, ROOM))); end(s);

    s = begin(a, b, 3, 1); uint8_t was = answer[alen - 10]; answer[alen - 10] = was == '1' ? '2' : '1';
    MUST(refused(finish(s, ROOM)));
    MUST(look("finish failed: a wrong share") == 0);
    answer[alen - 10] = was; MUST(refused(finish(s, ROOM))); end(s);

    s = begin(a, b, 4, 1); end(s);
    MUST(look("ended, never finished") == 0);
    MUST(finish(s, ROOM) == CLOSED);
    MUST(vb_mac_key_share_ssh_sign(a, ID, 15, out, ROOM) > 0 && out[0] == 1);
    MUST(vb_mac_key_share_ssh_cosign(a, ID, 16, data, dlen, 2, data, 63, out, ROOM) > 0 && out[0] == 3);
    MUST(look("a sign and a cosign that are refused") == 0);
    which = 78; uint8_t c[64]; s = number(vb_mac_key_share_ssh_sign(b, ID, 16, out, ROOM));
    MUST(vb_mac_ssh_sign_session_commitment(s, out, ROOM) == 68); memcpy(c, out + 4, 64);
    which = 4; MUST(vb_mac_key_share_ssh_cosign(a, ID, 16, data, dlen, 2, c, 64, out, ROOM) == 219 && !out[0]);
    MUST(look("a cosign") == 0); end(s);

    /* No random bytes: no session, no answer, no key. */
    dry = 1;
    MUST(vb_mac_key_share_ssh_sign(a, ID, 16, out, ROOM) == VB_NONE);
    MUST(vb_mac_key_share_ssh_cosign(a, ID, 16, data, dlen, 2, c, 64, out, ROOM) == VB_NONE);
    MUST(vb_mac_key_share_ssh_new_key(a, out, ROOM) == VB_NONE);
    MUST(vb_mac_key_share_ssh_sealed_share(a, own, olen, out, ROOM) == VB_NONE);
    dry = 0;

    which = 9; int32_t n = vb_mac_key_share_ssh_sealed_share(a, own, olen, sealed, ROOM); MUST(n > 0 && !sealed[0]);
    size_t slen = length(sealed + 1);
    look("after sshSealedShare");
    MUST(vb_mac_key_share_ssh_sealed_share(a, own, olen, out, (size_t)n - 1) == VB_TOO_SMALL);
    MUST(vb_mac_key_share_ssh_sealed_share(a, own, olen - 1, out, ROOM) > 0 && out[0] == 1);
    look("after two that are refused");
    end(a);
    look("the key share ended");
    MUST(vb_mac_ssh_open_share_begin(own, olen, sealed + 5, slen, out, ROOM) == 70);
    size_t xlen = file(argv[1], "shared", shared); MUST(xlen == 32);
    uint64_t k = number(vb_mac_ssh_open_share_finish(own, olen, sealed + 5, slen, shared, 32, out, ROOM));
    wipe(shared, ROOM);
    look("SshShare opened");
    s = begin(k, b, 1, 0); MUST(finish(s, ROOM) == 88 && !out[0]); end(s);
    MUST(look("it signed") == 0);
    which = 78; s = number(vb_mac_key_share_ssh_sign(b, ID, 16, out, ROOM)); which = 4;
    MUST(vb_mac_ssh_share_cosign(k, ID, 16, data, dlen, 2, c, 64, out, ROOM) == 219 && !out[0]);
    MUST(look("it co-signed") == 0); end(s);
    end(k);
    look("SshShare ended");
    MUST(file(argv[1], "shared", shared) == 32); sealed[slen] ^= 1;
    MUST(vb_mac_ssh_open_share_finish(own, olen, sealed + 5, slen, shared, 32, out, ROOM) > 0 && out[0] == 3);
    wipe(shared, ROOM);
    look("one that does not open");

    /* Two threads finish one session. */
    len = file(argv[1], "one.json", one); a = number(vb_mac_key_share_from_bytes(one, len, out, ROOM)); wipe(one, ROOM);
    enum { RACES = 2000 };
    for (int i = 0; i < RACES; i++) {
        pthread_t t[2]; raced = begin(a, b, 5, 1); atomic_store(&ready, 0);
        for (int j = 0; j < 2; j++) MUST(!pthread_create(&t[j], NULL, race, NULL));
        for (int j = 0; j < 2; j++) pthread_join(t[j], NULL);
        MUST(atomic_load(&won) == i + 1 && atomic_load(&lost) == i + 1); end(raced);
    }
    printf("  %d sessions finished by two threads at once: one signature each (%d calls refused as busy)\n", RACES, atomic_load(&busy));
    end(a); end(b);
    look("all ended");
    return 0;
}

/* Calls that need an object while another thread has it.
 *
 *   threads reconcile
 *   threads quick <file of residue_quick.py>
 *   threads pairing <file of residue_pairing.py>
 *
 * The library lends an object to one caller and tells a second one VB_CLOSED (-3). Swift never sees that: its
 * lock is held for the whole call. A caller that has no such lock asks again, so -3 must mean that nothing was
 * done and nothing used up. A second thread asks for the object again and again; the first does the work, asks
 * again on -3, and each answer must be the one it gets alone. broken/threads.txt has the copies that fail here.
 * Prints how often it was told -3: a row with none of them has tried nothing. */
#define getentropy look_getentropy
#include "residue_look.h"
#undef getentropy
#include <pthread.h>

int32_t vulti_blood_thread_enter(void);
void vulti_blood_thread_leave(void);
int32_t vulti_blood_last_trap_code(void);

static const uint8_t *drawn; static size_t drawn_n; static unsigned salt = 1;
/* What the handshake drew, when it is given; else bytes of a counter. */
int getentropy(void *to, size_t n) {
    uint8_t *p = to;
    if (drawn_n) {
        if (n > drawn_n) { puts("too much drawn"); exit(1); }
        for (size_t i = 0; i < n; i++) p[i] = drawn[i] ^ MASK;
        drawn += n; drawn_n -= n; return 0;
    }
    unsigned c = __atomic_fetch_add(&salt, 1, __ATOMIC_RELAXED);
    for (size_t j = 0; j < n; j++) p[j] = (uint8_t)((uint32_t)(256 * c + j + 1) * 0x9E3779B1u >> 23);
    return 0;
}

static long wrong, all_wrong, told, theirs; static int over;
static int bad(const char *what, int32_t n) { if (wrong < 8) printf("  %s: %d, first byte %d, trap %d, \"%.60s\"\n", what, (int)n, out[0], (int)vulti_blood_last_trap_code(), n > 5 && out[0] ? (char *)out + 5 : ""); return wrong++, 0; }
/* As the callers without a lock do. */
#define AGAIN(call) ({ int32_t n_; long k_ = 0; while ((n_ = (call)) == -3 && ++k_ < 20000000) __atomic_fetch_add(&told, 1, __ATOMIC_RELAXED); n_; })
#define S(x) (const uint8_t *)(x), sizeof(x) - 1
static uint64_t took(int32_t n) { uint64_t h; if (n != 9 || out[0]) { printf("not made: %d, %d\n", (int)n, out[0]); exit(1); } memcpy(&h, out + 1, 8); return h; }

static pthread_t other;
static void start(void *(*f)(void *)) { over = 0; told = theirs = 0; if (pthread_create(&other, 0, f, 0)) exit(2); }
static void stop(const char *what, int rounds) {
    __atomic_store_n(&over, 1, __ATOMIC_SEQ_CST); pthread_join(other, 0);
    printf("%s: %d rounds, -3 told %ld times, the other thread answered %ld times, %ld wrong\n", what, rounds, told, theirs, wrong);
    if (!told) { puts("  nothing was tried"); wrong++; }
    all_wrong += wrong; wrong = 0;
}
/* A moment between two calls, another each time: with none the first thread hardly ever has its turn. */
static int more(void) { static _Thread_local unsigned t; t = t * 1103515245 + 12345; for (volatile unsigned i = 0; i < (t >> 16) % 20000; i++) {} return !__atomic_load_n(&over, __ATOMIC_SEQ_CST); }
#define UNTIL_OVER while (more())

/* ---------------------------------------------------------------- a vault */
static uint64_t v, u, l;
static uint8_t frame[4096];
static size_t text(size_t at, const char *s) { uint32_t n = strlen(s); memcpy(frame + at, &n, 4); memcpy(frame + at + 4, s, n); return at + 4 + n; }
/* A login of its own. */
static size_t entry(size_t at, const char *id, uint64_t when) {
    at = text(at, id); at = text(at, "bank.com"); at = text(at, id); at = text(at, "a password"); at = text(at, "");
    frame[at++] = 0; memcpy(frame + at, &when, 8); memcpy(frame + at + 8, &when, 8); at += 16;
    memset(frame + at, 0, 64);
    /* deleted, file, code, passkey, edit of; no earlier passwords; item, page, owner's code; retired; second factor, keeps; no changes; note line, label; no other sites; agent's */
    return at + 5 + 4 + 3 + 8 + 2 + 4 + 4 + 4 + 4 + 1;
}
static void session(void) {
    static uint8_t deals[ROOM], mine[ROOM]; size_t d = 4, at = 4; uint64_t s[3], k; const uint8_t ids[3] = {1, 4, 5}; int32_t n;
    for (int i = 0; i < 3; i++) s[i] = took(vb_mac_setup_session_one_device(ids[i], S("c"), out, ROOM));
    memcpy(deals, &(uint32_t){3}, 4); memcpy(mine, &(uint32_t){3}, 4);
    for (int i = 0; i < 3; i++) {
        good(n = vb_mac_setup_session_dealing(s[i], out, ROOM)); memcpy(deals + d, out + 1, n - 1); d += n - 1;
        good(n = vb_mac_setup_session_share_for(s[i], 1, out, ROOM)); mine[at++] = ids[i]; memcpy(mine + at, out + 1, n - 1); at += n - 1;
    }
    k = took(vb_mac_setup_session_finalize(s[0], deals, d, mine, at, out, ROOM));
    for (int i = 0; i < 3; i++) end(s[i]);
    if (vb_mac_create_vault_unlocked(k, out, ROOM) != 17 || out[0]) exit(1);
    memcpy(&v, out + 1, 8); memcpy(&u, out + 9, 8); end(k);
}

static uint8_t theirs_frame[4096]; static size_t theirs_n;
static void *seals(void *x) {
    static uint8_t o[ROOM]; vulti_blood_thread_enter();
    UNTIL_OVER { int32_t n = vb_mac_unlocked_vault_seal_entry(u, v, theirs_frame, theirs_n, o, ROOM); if (n > 0 && !o[0]) theirs++; else if (n != -3) { printf("  the other thread's seal: %d\n", (int)n); wrong++; } }
    vulti_blood_thread_leave(); return x;
}
static void reconciles(int rounds) {
    static uint8_t much[1 << 21];
    session(); l = took(vb_mac_vault_log_new(out, ROOM));
    theirs_n = entry(0, "theirs", 5); memcpy(theirs_frame, frame, theirs_n);
    start(seals);
    for (int i = 0; i < rounds; i++) {
        char id[16]; sprintf(id, "e%d", i); size_t n = entry(0, id, 1000 + i); int32_t s, r; uint64_t list; uint32_t many;
        s = AGAIN(vb_mac_unlocked_vault_seal_entry(u, v, frame, n, out, ROOM)); if (s <= 5 || out[0]) { bad("sealEntry", s); continue; }
        static uint8_t put[ROOM]; memcpy(put, out + 5, s - 5);
        if (AGAIN(vb_mac_vault_log_add(l, put, s - 5, out, 1)) != 1) { bad("add", 0); continue; }
        r = AGAIN(vb_mac_unlocked_vault_reconcile(u, v, l, 5000, much, sizeof much));
        if (r <= 8 || much[0]) { bad("reconcile", r); continue; }
        memcpy(&many, much + 1, 4); if (many != (uint32_t)i + 1) bad("reconcile, how many entries", many);
        memcpy(&list, much + r - 8, 8); if (!list) { wrong++; if (wrong < 4) puts("  reconcile: its list has no number"); continue; }
        r = AGAIN(vb_mac_entry_index(list, S("\0\0\0\0"), out, ROOM)); if (r != 9) { bad("entryIndex", r); continue; }
        uint64_t ix = took(r); r = AGAIN(vb_mac_entry_index_count(ix, out, ROOM)); memcpy(&many, out, 4); if (r != 4 || many != (uint32_t)i + 1) bad("count", r);
        end(ix);
    }
    stop("reconcile, its list and an index of it, beside a thread that seals", rounds);
    end(u); end(l); end(v);
}

/* -------------------------------------------------------- the quick store */
static uint64_t store, memo;
static void *reads(void *x) {
    static uint8_t o[1 << 18]; vulti_blood_thread_enter();
    UNTIL_OVER { int32_t n = vb_mac_quick_store_to_bytes(store, o, sizeof o); if (n > 0) theirs++; else if (n != -3) { printf("  the other thread's bytes: %d\n", (int)n); wrong++; } }
    vulti_blood_thread_leave(); return x;
}
static void *seals_memo(void *x) {
    static uint8_t o[ROOM]; vulti_blood_thread_enter();
    /* No moment between: most of a seal is done without the memo. */
    while (!__atomic_load_n(&over, __ATOMIC_SEQ_CST)) { int32_t n = vb_mac_quick_key_memo_count(memo, o, ROOM); if (n == 8) n = vb_mac_quick_key_memo_seal(memo, u, S("own"), o, ROOM); if (n > 0) theirs++; else if (n != -3) { printf("  the other thread's memo: %d\n", (int)n); wrong++; } }
    vulti_blood_thread_leave(); return x;
}
static uint64_t rebuilds(void) { In a = in("entries"); uint64_t w = took(AGAIN(vb_mac_quick_store_rebuild_with_begin(memo, A(a), 1, out, ROOM))); done(); return w; }
static void quicks(int rounds) {
    memo = took(vb_mac_quick_key_memo_new(out, ROOM));
    uint64_t w = rebuilds(); In b = in("answers6"); store = took(vb_mac_quick_rebuild_finish(w, A(b), out, ROOM)); done(); end(w);
    start(reads);
    for (int i = 0; i < rounds; i++) {
        In c = in("credential"); int32_t n = AGAIN(vb_mac_quick_store_upsert_begin(store, S("bank.com"), A(c), out, ROOM));
        if (n != 9 || out[0]) { bad("upsertBegin", n); done(); continue; }
        uint64_t s = took(n); done(); In a = in("answers2"); n = AGAIN(vb_mac_quick_save_finish(s, A(a), out, ROOM));
        if (n != 2 || out[0] || out[1] != 1) bad("quickSaveFinish", n);
        done();
        /* Once, whoever asks again. */
        a = in("answers2"); n = AGAIN(vb_mac_quick_save_finish(s, A(a), out, ROOM)); if (n != -1) bad("quickSaveFinish, the second time", n);
        done(); end(s);
    }
    stop("a save into the quick store, beside a thread that reads it", rounds);
    session(); start(seals_memo);
    for (int i = 0; i < rounds; i++) {
        /* Forgotten, so that the memo has to be told all six again. */
        if (AGAIN(vb_mac_quick_key_memo_clear(memo, out, ROOM)) != 1) bad("clear", 0);
        w = rebuilds(); In a = in("answers6"); int32_t n = AGAIN(vb_mac_quick_rebuild_finish(w, A(a), out, ROOM));
        if (n != 9 || out[0]) bad("quickRebuildFinish", n); else end(took(n));
        done(); end(w);
        n = AGAIN(vb_mac_quick_key_memo_count(memo, out, ROOM)); if (n != 8 || out[0] != 6) bad("the memo's count", n);
    }
    stop("a rebuild, beside a thread that seals its memo", rounds);
    end(store); end(memo); end(u); end(v);
}

/* --------------------------------------------------------------- pairing */
static void draw(const char *name) { for (int i = 0; i < blob_count; i++) if (!strcmp(blobs[i].name, name)) { drawn = blobs[i].p; drawn_n = blobs[i].n; return; } exit(2); }
static uint64_t step; static int which; static long given;
/* Asks for the last step before its time: it is told that there is none, and gets it once when there is. */
static void *hurries(void *x) {
    static uint8_t o[ROOM]; vulti_blood_thread_enter();
    while (!__atomic_load_n(&over, __ATOMIC_SEQ_CST)) {
        uint64_t h = __atomic_load_n(&step, __ATOMIC_SEQ_CST); if (!h) continue;
        int32_t n = which ? vb_mac_session_responder_new_end(h, S("sig"), o, ROOM) : vb_mac_session_initiator_finish_end(h, S("sig"), o, ROOM);
        if (n == -3) __atomic_fetch_add(&told, 1, __ATOMIC_RELAXED); else theirs++;
        if (n > 0 && !o[0]) { uint64_t s; memcpy(&s, o + 1, 8); if (vb_mac_object_end(s, o, ROOM) != 1) wrong++; __atomic_store_n(&step, 0, __ATOMIC_SEQ_CST); __atomic_fetch_add(&given, 1, __ATOMIC_SEQ_CST); }
    }
    vulti_blood_thread_leave(); return x;
}
static void pairings(int rounds) {
    static uint8_t qr[512], answer[ROOM]; size_t qr_n, answer_n = 0; int32_t n;
    draw("draws_new"); In p = in("purpose"), k = in("key_a"), s; uint64_t i = made(vb_mac_session_initiator_new(A(p), A(k), out, ROOM));
    n = vb_mac_session_initiator_qr(i, out, ROOM); if (n < 200) exit(1); qr_n = n - 4; memcpy(qr, out + 4, qr_n); end(i);
    for (which = 1; which >= 0; which--) {
        given = 0; start(hurries);
        for (int r = 0; r < rounds; r++) {
            uint64_t h; long had = __atomic_load_n(&given, __ATOMIC_SEQ_CST);
            if (which) { p = in("peers_b"); h = made(vb_mac_session_responder_new_begin(qr, qr_n, A(p), out, ROOM)); }
            else {
                draw("draws_new"); p = in("purpose"); k = in("key_a"); i = made(vb_mac_session_initiator_new(A(p), A(k), out, ROOM));
                p = in("peers"); h = made(vb_mac_session_initiator_finish_begin(i, answer, answer_n, A(p), out, ROOM)); end(i);
            }
            draw(which ? "draws_b" : "draws_a"); s = in(which ? "seed_b" : "seed_a"); k = in(which ? "key_b" : "key_a");
            __atomic_store_n(&step, h, __ATOMIC_SEQ_CST);
            n = AGAIN(which ? vb_mac_session_responder_new_sign(h, A(k), A(s), out, ROOM) : vb_mac_session_initiator_finish_sign(h, A(s), out, ROOM));
            if (n <= 0 || out[0]) { bad(which ? "SessionResponder.init, to be signed" : "SessionInitiator.finish, to be signed", n); __atomic_store_n(&step, 0, __ATOMIC_SEQ_CST); }
            else for (long w = 0; __atomic_load_n(&given, __ATOMIC_SEQ_CST) == had; w++) if (w > 4000000000L) { puts("  the last step was never given"); wrong++; __atomic_store_n(&step, 0, __ATOMIC_SEQ_CST); break; }
            done(); drawn_n = 0;
            while (vb_mac_object_end(h, out, ROOM) == -3) {}
        }
        stop(which ? "SessionResponder.init, beside a thread in a hurry" : "SessionInitiator.finish, beside a thread in a hurry", rounds);
        if (!which) break;
        /* A whole answer, for the initiator. */
        p = in("peers_b"); uint64_t a = made(vb_mac_session_responder_new_begin(qr, qr_n, A(p), out, ROOM));
        draw("draws_b"); k = in("key_b"); s = in("seed_b"); good(vb_mac_session_responder_new_sign(a, A(k), A(s), out, ROOM)); done();
        s = in("sig_b"); uint64_t r = made(vb_mac_session_responder_new_end(a, A(s), out, ROOM)); end(a);
        n = vb_mac_session_responder_response(r, out, ROOM); if (n < 3000) exit(1); answer_n = n - 4; memcpy(answer, out + 4, answer_n); end(r);
    }
}

int main(int argc, char **argv) {
    setvbuf(stdout, NULL, _IONBF, 0);
    if (argc < 2) return 2;
    if (argc > 2) load(argv[2]);
    int rounds = getenv("ROUNDS") ? atoi(getenv("ROUNDS")) : 200;
    if (*argv[1] == 'r') reconciles(rounds); else if (*argv[1] == 'q') quicks(rounds); else pairings(rounds);
    puts(all_wrong ? "WRONG" : "right");
    return all_wrong != 0;
}

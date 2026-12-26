/* What the vault's list leaves in memory (residue_look.h).
 *
 *   residue_list <file of residue_list.py>
 *
 * With -DHOLD, of a library built `--with for-tests/list_hold`: a session's end too, and the end while other
 * threads ask its indexes, when each must hold nothing afterwards. */
#include "residue_look.h"
#include <pthread.h>

static const uint8_t none[4];
static void some(int32_t n) { if (n <= 0) { printf("no answer: %d\n", (int)n); exit(1); } wipe(out, ROOM); }
static void ask(uint64_t ix, const char *name, uint64_t only) { In a = in(name); some(vb_mac_entry_index_view(ix, A(a), only, out, ROOM)); done(); }
/* Every call there is. */
static void questions(uint64_t ix) {
    static const char *all[] = {"ask0", "ask1", "ask2", "ask3", "ask4", "ask5"};
    for (int i = 0; i < 6; i++) ask(ix, all[i], 0);
    some(vb_mac_entry_index_count(ix, out, ROOM)); some(vb_mac_entry_index_passkeys(ix, out, ROOM)); some(vb_mac_entry_index_factors(ix, 0, out, ROOM));
    In a = in("host"); some(vb_mac_entry_index_site(ix, A(a), none, 4, out, ROOM)); done();
    a = in("folder"); some(vb_mac_entry_index_files_in(ix, A(a), out, ROOM)); some(vb_mac_entry_index_count_in(ix, A(a), out, ROOM));
    some(vb_mac_entry_index_moved(ix, A(a), (const uint8_t *)"b", 1, out, ROOM)); done();
    a = in("query"); some(vb_mac_entry_index_files_found(ix, A(a), out, ROOM)); done();
    some(vb_mac_entry_index_folders(ix, none, 4, out, ROOM));
    uint64_t p = made(vb_mac_entry_index_pick(ix, none, 4, out, ROOM));
    ask(ix, "ask0", p); end(p);
}
static uint32_t count(uint64_t ix) { uint32_t n; if (vb_mac_entry_index_count(ix, out, ROOM) != 4) { puts("no count"); exit(1); } memcpy(&n, out, 4); return n; }
static uint64_t alone(void) { In e = in("entries"), w = in("words"); return made(vb_mac_entry_index_new(A(e), A(w), out, ROOM)); }

#ifdef HOLD
int32_t vulti_blood_thread_enter(void);
void vulti_blood_thread_leave(void);
static uint64_t two[2], ixs[4]; static volatile int go, over;
static void lists(void) { In e = in("entries"); int32_t n = vb_mac_test_list_alone(A(e), out, ROOM); if (n != 17) exit(1); memcpy(two, out + 1, 16); done(); }
static uint64_t index_of(uint64_t list) { return made(vb_mac_entry_index(list, none, 4, out, ROOM)); }
static uint8_t question[64]; static size_t question_n;
static void *asker(void *p) {
    static _Thread_local uint8_t o[4096]; uint64_t ix = *(uint64_t *)p; vulti_blood_thread_enter();
    while (!go) {}
    while (!over) if (vb_mac_entry_index_view(ix, question, question_n, 0, o, sizeof o) <= 0) { puts("not answered"); exit(1); }
    wipe(o, sizeof o); vulti_blood_thread_leave(); return 0;
}
static void session(void) {
    lists(); look("a session's list alive");
    uint64_t a = index_of(two[0]), b = index_of(two[0]);
    questions(a); look("and two indexes of it, one asked");
    if (vb_mac_test_lists_end(two[1], out, ROOM) != 1) exit(1);
    look("all ended but the indexes, the session gone");
    if (count(a) || count(b)) { puts("NOT EMPTIED"); exit(1); }
    if (vb_mac_entry_index(two[0], none, 4, out, ROOM) != -1) { puts("the list is there"); exit(1); }
    questions(a); end(a); end(b); look("all ended");
    /* An ask of no text: no pattern is in it. */
    question_n = 0; memcpy(question, "\1\0\0\0a\0\10\0\0\0\0\0\0", 13); question_n = 13;
    for (int round = 0; round < 400; round++) {
        pthread_t t[4]; lists(); go = over = 0;
        for (int i = 0; i < 4; i++) ixs[i] = index_of(two[0]);
        for (int i = 0; i < 4; i++) pthread_create(&t[i], 0, asker, &ixs[i]);
        go = 1; for (volatile int w = 0; w < round * 100; w++) {}
        if (vb_mac_test_lists_end(two[1], out, ROOM) != 1) exit(1);
        for (volatile int w = 0; w < 20000; w++) {}
        over = 1; for (int i = 0; i < 4; i++) pthread_join(t[i], 0);
        for (int i = 0; i < 4; i++) if (count(ixs[i])) { puts("NOT EMPTIED while asked"); exit(1); }
        if (round % 100 == 99) look("all ended but four indexes, asked meanwhile");
        for (int i = 0; i < 4; i++) end(ixs[i]);
    }
    look("all ended, 400 sessions");
}
#endif

int main(int argc, char **argv) {
    begin(argc, argv);
    in("password"); in("entries");
    if (!look("control: the vault's frame is there")) return 1;
    done();
    uint64_t ix = alone(); look("an index alive");
    ask(ix, "ask0", 0); look("asked, a search that finds nothing");
    ask(ix, "ask2", 0); look("asked, a search that finds logins");
    questions(ix); look("asked everything");
    end(ix); look("ended: with sites and names");
    secrets_only(); look("all ended");
    In e = in("cut"); if (vb_mac_entry_index_new(A(e), none, 4, out, ROOM) != -1) return 1;
    done(); look("all ended, a frame refused");
#ifdef HOLD
    session();
#endif
    return 0;
}

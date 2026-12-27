/* What the library leaves in memory of the quick store, the memo of the device key's answers, vault slots
 * and passkeys (residue_look.h).
 *
 *   residue_quick <file of residue_quick.py>
 *
 * It also seals a memo of several sites, opens it again and rebuilds with it: nothing is asked. */
#include "residue_look.h"

static uint8_t keep[ROOM], list[ROOM];
static uint64_t twice[4];
/* The first draw of a rebuild's first half and of a new passkey is a secret that is looked for: a nonce is not to be that. */
#define LATER (draws = 100)
/* What is sealed, kept with the mask on. */
static size_t store_it(const uint8_t *p, size_t n) { for (size_t i = 0; i < n; i++) keep[i] = p[i] ^ MASK; return n; }
static const uint8_t *kept_as_is(size_t n) { for (size_t i = 0; i < n; i++) list[i] = keep[i] ^ MASK; return list; }
__attribute__((unused)) static uint64_t (*const unused)(int32_t) = made;
static uint64_t took(int32_t n) { uint64_t h; if (n != 9 || out[0]) { printf("not made: %d, %d\n", (int)n, out[0]); exit(1); } memcpy(&h, out + 1, 8); return h; }
static uint32_t count(int32_t n) { uint32_t c; if (n < 5 || out[0]) { printf("no list: %d, %d\n", (int)n, out[0]); exit(1); } memcpy(&c, out + 1, 4); return c; }
static void is(uint32_t a, uint32_t b, const char *what) { if (a != b) { printf("%s: %u, not %u\n", what, a, b); exit(1); } }
static void said(int32_t n, int tag) { if (n < 1 || out[0] != tag) { printf("said %d, not %d\n", n < 1 ? (int)n : out[0], tag); exit(1); } }
static void see(const char *when) { done(); wipe(list, ROOM); look(when); }
#define S(x) (const uint8_t *)(x), sizeof(x) - 1

/* A vault and its session (residue_opening.c): the draws are those residue_quick.py knows. */
static uint64_t session(void) {
    static uint8_t deals[ROOM], mine[ROOM]; size_t d = 4, at = 4; uint64_t s[3], k; const uint8_t ids[3] = {1, 4, 5}; int32_t n;
    for (int i = 0; i < 3; i++) s[i] = took(vb_mac_setup_session_one_device(ids[i], S("c"), out, ROOM));
    memcpy(deals, &(uint32_t){3}, 4); memcpy(mine, &(uint32_t){3}, 4);
    for (int i = 0; i < 3; i++) {
        good(n = vb_mac_setup_session_dealing(s[i], out, ROOM)); memcpy(deals + d, out + 1, n - 1); d += n - 1;
        good(n = vb_mac_setup_session_share_for(s[i], 1, out, ROOM)); mine[at++] = ids[i]; memcpy(mine + at, out + 1, n - 1); at += n - 1;
    }
    k = took(vb_mac_setup_session_finalize(s[0], deals, d, mine, at, out, ROOM)); wipe(mine, ROOM);
    for (int i = 0; i < 3; i++) end(s[i]);
    if (draws != 20) { printf("%u draws\n", draws); exit(1); }
    if (vb_mac_create_vault_unlocked(k, out, ROOM) != 17 || out[0]) exit(1);
    memcpy(twice, out + 1, 16); end(k); end(twice[0]);
    return twice[1];
}

int main(int argc, char **argv) {
    int32_t n; uint64_t s, m, m2, u, w; In a, b, e; size_t kept;
    begin(argc, argv);
    a = in("entries"); if (!look("control: the entries are there")) return 1;
    done();

    puts("vault slots");
    is(count(vb_mac_vault_slot_derive_begin(S("main"), out, ROOM)), 1, "points of a slot");
    a = in("answers1"); s = took(vb_mac_vault_slot_derive_finish(S("main"), A(a), out, ROOM)); see("a slot alive");
    a = in("state"); LATER; good(n = vb_mac_vault_slot_seal(s, A(a), out, ROOM)); kept = store_it(out + 5, n - 5); see("seal");
    a = in("state"); LATER; good(vb_mac_vault_slot_seal_log(s, A(a), S("log"), S("}"), out, ROOM)); see("seal, from its parts");
    good(vb_mac_vault_slot_open(s, kept_as_is(kept), kept, out, ROOM)); see("open");
    keep[99] ^= 1; said(vb_mac_vault_slot_open(s, kept_as_is(kept), kept, out, ROOM), 3); see("open refused");
    end(s);
    a = in("refused0"); said(vb_mac_vault_slot_decoy_finish(A(a), out, ROOM), 7); see("all ended (a slot; one the key refused)");

    puts("entries and passkeys");
    a = in("entries"); is(count(vb_mac_quick_find_in_entries_ranked(A(a), S("\1\0\0\0\2\0\0\0e1"), S("bank.com"), out, ROOM)), 1, "found"); see("quickFindInEntriesRanked");
    a = in("entries"); if (vb_mac_changed_since(A(a), 0, S("\0\0\0\0"), out, ROOM) != 4 || out[0] != 4) return 1; see("changedSince");
    a = in("entries"); if (vb_mac_passkey_folds(A(a), out, ROOM) != 4) return 1; see("passkeyFolds");
    a = in("entries"); if (vb_mac_passkey_identities(A(a), out, ROOM) < 9) return 1; see("passkeyIdentities");
    good(vb_mac_passkey_create(S("example.com"), S("h"), S("ann"), S(""), 1, out, ROOM)); see("passkeyCreate");
    memset(list, 7, 32);
    a = in("passkey"); good(vb_mac_passkey_register(A(a), list, 32, out, ROOM)); see("passkeyRegister");
    a = in("passkey"); good(vb_mac_passkey_assert(A(a), list, 32, out, ROOM)); see("passkeyAssert");
    a = in("passkey"); said(vb_mac_passkey_assert(A(a), list, 31, out, ROOM), 1); see("all ended (passkeyAssert refused)");

    puts("a rebuild");
    m = took(vb_mac_quick_key_memo_new(out, ROOM));
    a = in("entries"); w = took(vb_mac_quick_store_rebuild_with_begin(m, A(a), 1, out, ROOM)); see("begun: what was handed over is held");
    is(count(vb_mac_quick_rebuild_points(w, out, ROOM)), 6, "points of the rebuild");
    a = in("refused3"); LATER; said(vb_mac_quick_rebuild_finish(w, A(a), out, ROOM), 7); see("refused at the fourth: the memo has three");
    end(w); see("and the rebuild ended");
    if (vb_mac_quick_key_memo_count(m, out, ROOM) != 8 || out[0] != 3) return 1;
    a = in("entries"); w = took(vb_mac_quick_store_rebuild_with_begin(m, A(a), 1, out, ROOM)); see("begun again: three known");
    is(count(vb_mac_quick_rebuild_points(w, out, ROOM)), 3, "points that are left"); end(w); see("given up");
    vb_mac_quick_key_memo_clear(m, out, ROOM); see("the memo cleared");
    a = in("entries"); w = took(vb_mac_quick_store_rebuild_ranked_begin(m, A(a), S("\0\0\0\0"), 1, out, ROOM));
    b = in("answers6"); LATER; s = took(vb_mac_quick_rebuild_finish(w, A(b), out, ROOM)); end(w); see("rebuilt: the memo has all six");
    a = in("entries"); w = took(vb_mac_quick_store_rebuild_with_begin(m, A(a), 1, out, ROOM)); see("begun with all known");
    is(count(vb_mac_quick_rebuild_points(w, out, ROOM)), 0, "points with a whole memo");
    a = in("wrong1"); LATER; end(took(vb_mac_quick_rebuild_finish(w, A(a), out, ROOM))); end(w); see("and done");

    puts("the memo sealed");
    u = session(); see("a session open");
    LATER; n = vb_mac_quick_key_memo_seal(m, u, S("own"), out, ROOM); if (n != 4 + 40 + 4 + 3 + 6 * 97) return 1;
    kept = store_it(out + 4, n - 4); see("seal");
    m2 = took(vb_mac_quick_key_memo_open(u, S("own"), kept_as_is(kept), kept, out, ROOM)); see("open: a second memo");
    if (vb_mac_quick_key_memo_count(m2, out, ROOM) != 8 || out[0] != 6) return 1;
    a = in("entries"); w = took(vb_mac_quick_store_rebuild_with_begin(m2, A(a), 1, out, ROOM));
    is(count(vb_mac_quick_rebuild_points(w, out, ROOM)), 0, "points with the memo of the disk"); end(w); end(m2);
    m2 = took(vb_mac_quick_key_memo_open(u, S("other"), kept_as_is(kept), kept, out, ROOM)); see("another key's: an empty one");
    end(m2); end(u); end(m); see("all ended (memos and session; a store is alive)");

    puts("the store");
    a = in("answers1"); is(count(vb_mac_quick_store_get_finish(s, S("bank.com"), A(a), out, ROOM)), 1, "get"); see("get");
    a = in("answers1"); is(count(vb_mac_quick_store_find_finish(s, S("bank"), A(a), out, ROOM)), 1, "find"); see("find");
    a = in("answers1"); is(count(vb_mac_quick_store_find_with_files_finish(s, S("bank"), A(a), out, ROOM)), 1, "findWithFiles"); see("findWithFiles");
    a = in("exampleanswer"); is(count(vb_mac_quick_store_passkeys_finish(s, S("example.com"), S("\0\0\0\0"), A(a), out, ROOM)), 1, "passkeys"); see("passkeys");
    a = in("wrong1"); is(count(vb_mac_quick_store_get_finish(s, S("bank.com"), A(a), out, ROOM)), 0, "get with another key"); see("get, no such slot");
    a = in("refused0"); said(vb_mac_quick_store_get_finish(s, S("bank.com"), A(a), out, ROOM), 7); see("get refused");
    e = in("credential"); w = took(vb_mac_quick_store_upsert_begin(s, S("bank.com"), A(e), out, ROOM)); see("a save begun: the login is held");
    is(count(vb_mac_quick_save_points(w, out, ROOM)), 2, "points of a save");
    a = in("answers2"); LATER; good(vb_mac_quick_save_finish(w, A(a), out, ROOM)); see("a save done, not ended");
    end(w);
    e = in("credential"); w = took(vb_mac_quick_store_upsert_edit_begin(s, S("bank.com"), S("ann"), A(e), out, ROOM));
    a = in("refused1"); LATER; said(vb_mac_quick_save_finish(w, A(a), out, ROOM), 7); see("an edit refused the second time"); end(w);
    e = in("credential"); w = took(vb_mac_quick_store_upsert_begin(s, S("bank.com"), A(e), out, ROOM)); end(w); see("a save given up");
    end(s); see("all ended");

    puts("texts of 23 bytes or fewer, which no block of their own holds");
    a = in("shortentries"); vb_mac_changed_since(A(a), 0, S("\0\0\0\0"), out, ROOM); see("changedSince: only read and wiped");
    a = in("shortentries"); is(count(vb_mac_quick_find_in_entries_ranked(A(a), S("\0\0\0\0"), S("bank.com"), out, ROOM)), 2, "found"); see("quickFindInEntriesRanked");
    a = in("shortentries"); w = took(vb_mac_quick_store_rebuild_begin(A(a), 0, out, ROOM)); see("a rebuild begun");
    a = in("answers6"); LATER; s = took(vb_mac_quick_rebuild_finish(w, A(a), out, ROOM)); see("rebuilt, not ended"); end(w); see("and ended");
    a = in("answers1"); is(count(vb_mac_quick_store_get_finish(s, S("bank.com"), A(a), out, ROOM)), 2, "get"); see("get");
    e = in("shortlogin"); w = took(vb_mac_quick_store_upsert_begin(s, S("bank.com"), A(e), out, ROOM)); see("a save begun");
    a = in("answers2"); LATER; good(vb_mac_quick_save_finish(w, A(a), out, ROOM)); see("saved, not ended"); end(w); see("and ended");
    a = in("answers1"); is(count(vb_mac_quick_store_get_finish(s, S("bank.com"), A(a), out, ROOM)), 3, "get"); see("get again");
    end(s); see("the store ended");
    return 0;
}

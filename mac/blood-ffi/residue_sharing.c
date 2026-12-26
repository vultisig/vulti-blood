/* What the library leaves in memory of a vault's entries after the sharing
 * calls (residue_look.h): grants.blood holds no object, so after each call
 * nothing of them should be there.
 *
 *   residue_sharing <file of residue_sharing.py> */
#include "residue_look.h"

static uint64_t twice[4];
static const uint8_t *TEXT(const char *s) { return (const uint8_t *)s; }
static void several(int32_t n, int many) { if (n != 1 + 8 * many || out[0]) { printf("not made: %d\n", (int)n); exit(1); } memcpy(twice, out + 1, 8 * many); wipe(out, 64); }
static int32_t some(int32_t n) { if (n <= 0) { printf("not done: %d\n", (int)n); exit(1); } return n; }
static void not(int32_t n) { if (n != -1) { printf("not refused: %d\n", (int)n); exit(1); } }
static void u32(uint8_t *p, uint32_t v) { memcpy(p, &v, 4); }

/* A vault and its session, as residue_opening.c makes them. */
static void a_vault(void) {
    static uint8_t deals[1 << 18], sent[1 << 16]; size_t deals_n = 4, sent_n = 4; int32_t n;
    static const uint8_t ids[3] = {1, 4, 5}; uint64_t s[3];
    for (int i = 0; i < 3; i++) { n = vb_mac_setup_session_one_device(ids[i], TEXT("c"), 1, out, ROOM); several(n, 1); s[i] = twice[0]; }
    u32(deals, 3); u32(sent, 3);
    for (int i = 0; i < 3; i++) {
        good(n = vb_mac_setup_session_dealing(s[i], out, ROOM)); memcpy(deals + deals_n, out + 1, n - 1); deals_n += n - 1;
        good(n = vb_mac_setup_session_share_for(s[i], 1, out, ROOM)); sent[sent_n++] = ids[i]; memcpy(sent + sent_n, out + 1, n - 1); sent_n += n - 1;
    }
    several(vb_mac_setup_session_finalize(s[0], deals, deals_n, sent, sent_n, out, ROOM), 1); uint64_t k = twice[0];
    several(vb_mac_create_vault_unlocked(k, out, ROOM), 2);
    for (int i = 0; i < 3; i++) end(s[i]);
    end(k); wipe(sent, sent_n);
}

int main(int argc, char **argv) {
    static uint8_t package[1 << 16], vault[8192], sealed[1 << 16], save[1 << 16]; int32_t n, vault_n, sealed_n, save_n; int left = 0;
    begin(argc, argv);
    In e = in("entries"), s = in("state"), a;
    if (!look("control: the entries are there")) return 1;
    done();
#define CALL(what, check, name, ...) do { e = in("entries"); s = in("state"); check(vb_mac_##name(__VA_ARGS__, out, ROOM)); done(); left += look(what); } while (0)
    CALL("shareableKinds", some, shareable_kinds, A(e));
    CALL("sharedLogins", some, shared_logins, A(s), A(e));
    e = in("entries"); s = in("state"); if (vb_mac_shared_logins(A(s), A(e), out, 100) != -2) return 1; done(); left += look("sharedLogins, no room");
    CALL("sharedLogins, the frame cut short", not, shared_logins, A(s), e.p, e.n - 1);
    CALL("sharedLogins, a state that is none", not, shared_logins, s.p, s.n - 1, A(e));
    CALL("sharedBlobs", some, shared_blobs, A(s), A(e));
    CALL("sharedIds", some, shared_ids, A(s), A(e));
    CALL("sharedDigest", some, shared_digest, A(s), A(e));
    CALL("memberLogins, a person", some, member_logins, A(s), A(e), TEXT("m2"), 2, 9, TEXT("\0\0\0\0"), 4);
    CALL("memberLogins, a bot on Ask first", some, member_logins, A(s), A(e), TEXT("m1"), 2, 9, TEXT("\0\0\0\0"), 4);
    CALL("runningGrants", some, running_grants, A(s), A(e), TEXT("m1"), 2, 9);
    if (vb_mac_shared_logins(TEXT(""), 0, TEXT(""), 0, out, ROOM) != -1) return 1;
    a = in("one"); some(vb_mac_grant_item(A(a), out, ROOM)); done(); left += look("grantItem, a login");
    a = in("key"); some(vb_mac_grant_item(A(a), out, ROOM)); done(); left += look("grantItem, a secret key");
    a = in("one"); some(vb_mac_accepted_save_id(A(a), TEXT("x"), 1, out, ROOM)); done(); left += look("acceptedSaveId");
    In own = in("own"); a = in("grant"); good(vb_mac_seal_login_grant(A(own), A(a), out, ROOM)); done(); left += look("sealLoginGrant");
    a = in("grant"); refused(vb_mac_seal_login_grant(TEXT("no key"), 6, A(a), out, ROOM)); left += look("sealLoginGrant refused (no key)");
    own = in("own"); a = in("grant"); if (vb_mac_seal_login_grant(A(own), A(a), out, 100) != -2) return 1; done(); left += look("sealLoginGrant, no room");

    a_vault(); uint64_t v = twice[0], u = twice[1];
    left += look("a vault made");
    good(n = vb_mac_vault_to_bytes(v, out, ROOM)); vault_n = n - 5; memcpy(vault, out + 5, vault_n); done();
#define PACK() (a = in("package"), own = in("own"), u32(package, vault_n), memcpy(package + 4, vault, vault_n), memcpy(package + 4 + vault_n, a.p, a.n), 4 + vault_n + a.n)
    n = PACK(); int32_t got = vb_mac_seal_share_package(A(own), package, n, out, ROOM); wipe(package, n); good(got);
    sealed_n = got - 5; memcpy(sealed, out + 5, sealed_n); done(); left += look("sealSharePackage");
    n = PACK(); got = vb_mac_seal_share_package(TEXT("no key"), 6, package, n, out, ROOM); wipe(package, n); refused(got); left += look("sealSharePackage refused (no key)");
    n = PACK(); got = vb_mac_seal_share_package(A(own), package, n - 1, out, ROOM); wipe(package, n); done(); not(got); left += look("sealSharePackage, the frame cut short");
    own = in("own"); good(vb_mac_open_share_package_begin(A(own), sealed, sealed_n, out, ROOM)); done(); left += look("openSharePackageBegin");
    own = in("own"); a = in("x"); good(vb_mac_open_share_package_finish(A(own), sealed, sealed_n, A(a), out, ROOM)); done(); left += look("openSharePackageFinish");
    own = in("own"); a = in("x"); if (vb_mac_open_share_package_finish(A(own), sealed, sealed_n, A(a), out, 99) != -2) return 1; done(); left += look("openSharePackageFinish, no room");
    sealed[sealed_n - 1] ^= 1; own = in("own"); a = in("x"); refused(vb_mac_open_share_package_finish(A(own), sealed, sealed_n, A(a), out, ROOM)); left += look("openSharePackageFinish refused (damaged)");

    a = in("one"); n = vb_mac_vault_seal_entry(v, A(a), save, sizeof save); if (n <= 0 || save[0]) return 1;
    save_n = n - 5; done(); left += look("a member's save sealed (vaultSealEntry)");
    a = in("one"); some(vb_mac_unlocked_vault_accepted_id_of(u, save + 5, save_n, out, ROOM)); done(); left += look("acceptedIdOf");
    CALL("memberSaveAllowed", some, unlocked_vault_member_save_allowed, u, save + 5, save_n, A(e), A(s));
    save[save_n] ^= 1; CALL("memberSaveAllowed, a save that does not open", some, unlocked_vault_member_save_allowed, u, save + 5, save_n, A(e), A(s));
    end(u); end(v);
    left += look("all ended");
    printf("%d copies in all\n", left);
    return 0;
}

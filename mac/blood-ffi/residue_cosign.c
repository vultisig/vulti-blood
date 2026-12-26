/* What the library leaves of a co-signer's enrollment and answers in memory
 * (residue_look.h).
 *
 *   residue_cosign <file of residue_inputs.py cosign> */
#include "residue_look.h"

/* A `list<bytes>` of two, in a place of its own. */
static In two(In a, In b) {
    In l = {calloc(1, ROOM), 0}; uint32_t n = 2;
    memcpy(l.p, &n, 4); l.n = 4;
    for (int i = 0; i < 2; i++) { In x = i ? b : a; n = (uint32_t)x.n; memcpy(l.p + l.n, &n, 4); memcpy(l.p + l.n + 4, x.p, x.n); l.n += 4 + x.n; }
    return lent[lents++] = l;
}

int main(int argc, char **argv) {
    In a, b, c, d; begin(argc, argv);
    in("a"); in("b"); in("part_a"); in("part_b"); in("shared");
    if (!look("control: the inputs are there")) return 1;
    done();
    static uint8_t id; id = 0; { In i = in("id"); id = i.p[0]; done(); }
    a = in("a"); uint64_t ha = made(vb_mac_key_share_from_bytes(A(a), out, ROOM));
    look("member a's share alive");
    a = in("pair"); b = in("seed"); good(vb_mac_enroll_part(ha, A(a), id, A(b), out, ROOM)); done(); look("enrollPart");
    a = in("pair"); b = in("seed"); refused(vb_mac_enroll_part(ha, A(a), 16, A(b), out, ROOM)); look("refused (id 16)");
    draws = 5; if (vb_mac_new_enroll_seed(out, ROOM) != 36) return 1;
    done(); look("newEnrollSeed");

    a = in("part_a"); b = in("part_b"); c = in("public"); d = two(a, b);
    uint64_t hc = made(vb_mac_enroll_cosigner(id, A(c), A(d), out, ROOM)); look("enrollCosigner: its share alive");
    a = in("part_a"); b = in("part_a"); c = in("public"); d = two(a, b); refused(vb_mac_enroll_cosigner(id, A(c), A(d), out, ROOM)); look("refused: no share of that key");
    a = in("part_a"); b = in("part_b"); b.p[b.n - 1] = 'x'; c = in("public"); d = two(a, b); refused(vb_mac_enroll_cosigner(id, A(c), A(d), out, ROOM)); look("refused: a part that does not read");
    uint64_t h2 = made(vb_mac_share_with_cosigner(ha, id, out, ROOM)); look("shareWithCosigner: a second a"); end(h2); done(); look("that one ended");
    refused(vb_mac_share_with_cosigner(ha, 3, out, ROOM)); look("refused (id 3)");

    a = in("challenge"); b = two(a, a); good(vb_mac_cosign_unlock(hc, A(a), A(b), out, ROOM)); done(); look("cosignUnlock");
    a = in("challenge"); b = in("other"); c = two(b, b); refused(vb_mac_cosign_unlock(hc, A(a), A(c), out, ROOM)); look("refused: not a challenge of the vault");
    good(vb_mac_prove_holds_share(ha, (const uint8_t *)"context", 7, out, ROOM)); done(); look("proveHoldsShare");

    a = in("sealed_part"); b = in("own"); good(vb_mac_seal_enroll_part(A(a), A(b), out, ROOM)); done(); look("sealEnrollPart");
    a = in("sealed_part"); refused(vb_mac_seal_enroll_part(A(a), (const uint8_t *)"x", 1, out, ROOM)); look("refused: a bad key");
    a = in("own"); b = in("sealed"); good(vb_mac_open_enroll_part_begin(A(a), A(b), out, ROOM)); done(); look("openEnrollPartBegin");
    a = in("own"); b = in("sealed"); c = in("shared"); good(vb_mac_open_enroll_part_finish(A(a), A(b), A(c), out, ROOM)); done(); look("openEnrollPartFinish");
    a = in("own"); b = in("sealed"); c = in("shared"); b.p[b.n - 1] ^= 1; refused(vb_mac_open_enroll_part_finish(A(a), A(b), A(c), out, ROOM)); look("refused: a damaged one");
    end(hc); end(ha); done();
    look("all ended");
    return 0;
}

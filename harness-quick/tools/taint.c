/* Which branches and addresses of blood/quick depend on the device key: every
 * operation that is given one, with its 32 bytes marked as never written, under
 * valgrind (harness-quick/tools/taint.sh). What a call gives back is marked as
 * known again, as its caller may use it. */
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <valgrind/memcheck.h>

int64_t vq_key(int64_t, const uint8_t *, uint64_t, const uint8_t *, uint64_t, uint8_t *, uint64_t);
int64_t vq_blind_slot(const uint8_t *, uint64_t, const uint8_t *, uint64_t, const uint8_t *, uint64_t, const uint8_t *, uint64_t,
                      const uint8_t *, uint64_t, int64_t, uint8_t *, uint64_t);
/* The harness's: neither is asked here. */
int64_t vq_host_psl_domain(const uint8_t *n, uint64_t l, uint8_t *o, uint64_t c) { return -1; }
int64_t vq_host_device_ecdh(const uint8_t *n, uint64_t l, uint8_t *o, uint64_t c) { return -1; }

int main(void) {
    uint8_t key[32], peer[65], out[128];
    int bad = 0;
    for (int seed = 1; seed < 4; seed++) {
        for (int i = 0; i < 32; i++) key[i] = (uint8_t)(i * 37 + seed * 91 + 5);
        bad |= vq_key(3, key, 32, 0, 0, peer, sizeof peer) != 65;
        key[7] ^= 0x5a;
        VALGRIND_MAKE_MEM_UNDEFINED(key, 32);
        for (int what = 1; what <= 4; what++) {
            int64_t n = vq_key(what, key, 32, peer, 65, out, sizeof out);
            VALGRIND_MAKE_MEM_DEFINED(&n, 8);
            VALGRIND_MAKE_MEM_DEFINED(out, sizeof out);
            bad |= n <= 0;
        }
        int64_t n = vq_blind_slot(key, 32, (const uint8_t *)"name:github", 11, (const uint8_t *)"dst", 3, (const uint8_t *)"t", 1,
                                  (const uint8_t *)"k", 1, -1, out, sizeof out);
        VALGRIND_MAKE_MEM_DEFINED(&n, 8);
        bad |= n != 96;
        VALGRIND_MAKE_MEM_DEFINED(key, 32);
    }
    printf(bad ? "A CALL FAILED\n" : "every call answered\n");
    return bad;
}

/* keyring_ct.py's program, under valgrind: what is secret counts as undefined memory, so each branch or address that depends on it is told.
 *   keyring_ct public|key|lock|unlock      made-up inputs alone */
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <valgrind/memcheck.h>
int64_t vk_public(const uint8_t *, size_t, uint8_t *, size_t);
int64_t vk_key(const uint8_t *, size_t, const uint8_t *, size_t, uint8_t *, size_t);
int64_t vk_lock(const uint8_t *, size_t, const uint8_t *, size_t, const uint8_t *, size_t, uint8_t *, size_t);
int64_t vk_unlock(const uint8_t *, size_t, const uint8_t *, size_t, const uint8_t *, size_t, uint8_t *, size_t);
#define SECRET(p) VALGRIND_MAKE_MEM_UNDEFINED(p, sizeof p)
int main(int c, char **v) {
    uint8_t mine[128], theirs[128], key[16], iv[16], plain[39], sealed[48], out[128]; int64_t r = -1; const char *w = c > 1 ? v[1] : "";
    for (int i = 0; i < 128; i++) { mine[i] = 37 * i + 11; theirs[i] = 91 * i + 5; }
    for (int i = 0; i < 16; i++) { key[i] = 13 * i + 7; iv[i] = 5 * i + 1; }
    for (int i = 0; i < 39; i++) plain[i] = 3 * i + 2;
    if (!strcmp(w, "public")) { SECRET(mine); r = vk_public(mine, 128, out, 128); }
    if (!strcmp(w, "key")) { SECRET(mine); r = vk_key(theirs, 128, mine, 128, out, 16); }
    if (!strcmp(w, "lock")) { SECRET(key); SECRET(plain); r = vk_lock(key, 16, iv, 16, plain, 39, out, 48); }
    if (!strcmp(w, "unlock")) { vk_lock(key, 16, iv, 16, plain, 39, sealed, 48); SECRET(key); r = vk_unlock(key, 16, iv, 16, sealed, 48, out, 128); }
    /* The marks must hold: what came out hangs on the secret. */
    int marked = VALGRIND_CHECK_MEM_IS_DEFINED(out, 16) != 0;
    VALGRIND_MAKE_MEM_DEFINED(&r, sizeof r);
    printf("result %ld marked %d\n", (long)r, marked);
    return 0;
}

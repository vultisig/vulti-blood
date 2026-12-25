/* For wipe.rs: hides a made-up key in a picture and reads it back through the
 * library argv[1], wipes its own buffers, and counts what is left of the key in
 * all the memory the process can write (Blood has its own allocator, so
 * watching malloc and free would miss most of it). macOS only.
 * argv[2]: "ok", or "control", with one copy of each left on purpose. Prints,
 * for the key, its bits, its coded bits, the tile and the soft values, the
 * copies outside the stacks and, after a slash, on them. */
#include <dlfcn.h>
#include "vb_scan.h"
#ifdef __APPLE__
#include <mach/vm_statistics.h>
#endif
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

enum { W = 1024, H = 800, N = 32, CODED = 498, KINDS = 5, LEN = 32 };
static const char *NAME[KINDS] = {"key", "bits", "coded", "tile", "soft"};

/* What to look for, each byte xor 0x5a: this program's own image must not
 * have it as it is. */
static uint8_t masked[KINDS][LEN];
static size_t length[KINDS] = {12, LEN, LEN, LEN, LEN};

static void learn(int kind, const uint8_t *p) {
    for (size_t i = 0; i < length[kind]; i++) masked[kind][i] = p[i] ^ 0x5a;
}

static int is_at(int kind, const uint8_t *p) {
    for (size_t i = 0; i < length[kind]; i++)
        if ((p[i] ^ 0x5a) != masked[kind][i]) return 0;
    return 1;
}

/* What a region holds of each. */
static void count(const uint8_t *from, size_t size, int n[KINDS]) {
    for (const uint8_t *p = from; p + LEN <= from + size; p++)
        for (int k = 0; k < KINDS; k++)
            if ((*p ^ 0x5a) == masked[k][0]) n[k] += is_at(k, p);
}

#ifdef __APPLE__
static void look(int heap[KINDS], int stack[KINDS]) {
    mach_vm_address_t at = 0;
    mach_vm_size_t size;
    for (;; at += size) {
        vm_region_extended_info_data_t info;
        mach_msg_type_number_t count_ = VM_REGION_EXTENDED_INFO_COUNT;
        mach_port_t object;
        if (mach_vm_region(mach_task_self(), &at, &size, VM_REGION_EXTENDED_INFO, (vm_region_info_t)&info, &count_, &object))
            return;
        if ((info.protection & 3) != 3) continue;
        count((const uint8_t *)at, size, info.user_tag == VM_MEMORY_STACK ? stack : heap);
    }
}
#else
static void one(const uint8_t *p, size_t n, void *x) { count(p, n, ((int **)x)[vb_region_is_stack]); }
static void look(int heap[KINDS], int stack[KINDS]) {
    int *into[2] = {heap, stack};
    vb_writable(one, into);
}
#endif

typedef const uint8_t *In;
#define FN(name, ...) int32_t (*name)(__VA_ARGS__) = dlsym(lib, "vb_picture_key_" #name); if (!name) return 2
#define ALL(x) (In)(x), sizeof(x)

int main(int argc, char **argv) {
    void *lib = argc == 3 ? dlopen(argv[1], RTLD_NOW) : NULL;
    if (!lib) return 1;
    FN(format, In, size_t, uint64_t, uint8_t *, size_t);
    FN(tile, In, size_t, uint64_t, In, size_t, uint8_t *, size_t);
    FN(embed, In, size_t, uint64_t, uint64_t, In, size_t, In, size_t, In, size_t, uint64_t, uint8_t *, size_t);
    FN(find, In, size_t, uint64_t, uint64_t, uint8_t *, size_t);
    FN(soft, In, size_t, uint64_t, In, size_t, uint64_t, uint64_t, uint64_t, uint8_t *, size_t);
    FN(decode, In, size_t, uint64_t, In, size_t, uint64_t, uint64_t, uint64_t, uint8_t *, size_t);

    size_t px = 4 * W * H, room = px + 64;
    uint8_t *in = calloc(room, 1), *out = calloc(room, 1), *img = calloc(room, 1), *key = calloc(16, 1);
    uint32_t cells = N, seed = 7;
    float shape[2] = {10.0f, 0.3f}, strength[5] = {0.03f, 0.7f, 0.06f, 0.45f, 0.0f};
    uint8_t params[12];
    memcpy(params, &cells, 4), memcpy(params + 4, shape, 8);
    for (int i = 0; i < 16; i++) key[i] = (uint8_t)(i * 73 + 41);
    for (size_t i = 0; i < W * H; i++) {
        seed ^= seed << 13, seed ^= seed >> 17, seed ^= seed << 5;
        uint8_t v = 90 + i / W / 16 + seed % 4;
        in[4 * i] = in[4 * i + 1] = in[4 * i + 2] = v, in[4 * i + 3] = 255;
    }

    /* What the secrets look like. */
    learn(0, key);
    if (format(key, 16, 0, out, room) != 160 + CODED) return 3;
    learn(1, out + 16), learn(2, out + 160 + 16);
    if (tile(key, 16, 0, ALL(params), out, room) != 4 * N * N) return 4;
    learn(3, out + 64);

    /* Hide, and read back. */
    if (embed(in, px, W, H, key, 16, ALL(params), ALL(strength), 0, out, room) != (int32_t)px) return 5;
    memcpy(in, out, px);
    if (find(in, px, W, H, out, room) != 20 || memcmp(out + 4, key, 16)) return 6;

    /* The soft values of the plain map, then a decoding from the same. */
    uint32_t side[2] = {W, H};
    memcpy(img, side, 8);
    for (size_t i = 0; i < W * H; i++) {
        float y = (0.299f * in[4 * i] + 0.587f * in[4 * i + 1] + 0.114f * in[4 * i + 2]) / 255.0f;
        memcpy(img + 8 + 4 * i, &y, 4);
    }
    float at[6] = {4.5f, 4.5f, 10.0f, 0.0f, 0.0f, 10.0f}, ten = 10.0f;
    uint32_t cp;
    memcpy(&cp, &ten, 4);
    if (soft(img, 8 + px, N, ALL(at), cp, 0, 0, out, room) != 12 + 4 * CODED) return 7;
    learn(4, out + 12 + 64);
    if (decode(img, 8 + px, N, ALL(at), cp, 0, 0, out, room) != 28 || memcmp(out + 4, key, 16)) return 8;

    memset_s(key, 16, 0, 16);
    memset_s(in, room, 0, room);
    memset_s(out, room, 0, room);
    memset_s(img, room, 0, room);
    if (argv[2][0] == 'c')
        for (int k = 0; k < KINDS; k++)
            for (size_t i = 0; i < length[k]; i++) out[64 * k + i] = masked[k][i] ^ 0x5a;
    int heap[KINDS] = {0}, stack[KINDS] = {0};
    look(heap, stack);
    for (int k = 0; k < KINDS; k++) printf("%s %d/%d\n", NAME[k], heap[k], stack[k]);
}

/* For wipe.rs: exports made-up logins through the library argv[1], wipes its
 * own two buffers, and counts what is left of the logins in all the memory
 * the process can write (Blood has its own allocator, so watching malloc and
 * free would miss most of it). macOS only.
 * argv[2]: "ok"; "small", no room for the text; "bad", the last document is
 * refused; "control", with one copy left on purpose. Prints the result and
 * the count. */
#include <dlfcn.h>
#include <mach/mach.h>
#include <mach/mach_vm.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

/* The marker each text has in it, MARKER, one letter on: this program's own
 * image must not have it. In DOC a '~' and five more stand for it. */
static const char NEXT[] = "NBSLFS";
#define M "~-----"
#define DOC "{\"id\":\"%u\",\"host\":\"" M "h%s.com\",\"username\":\"" M "u\\n%s\",\"password\":\"" M "p\\\"%s\"," \
    "\"notes\":\"" M "n%s\",\"quick\":false,\"updated_at\":1,\"login_url\":\"https://" M "l%.*s.com/" M "a/%s" \
    "?action=" M "&page=" M "q\",\"password_history\":[{\"password\":\"" M "\\to%s\",\"replaced_at\":1}]," \
    "\"totp\":{\"secret\":\"" M "AAAA%.*s\",\"issuer\":\"" M ":i%s\",\"account\":\"" M ":a%s\",\"digits\":6," \
    "\"period\":30}%s}"

static void mark(char *s) {
    for (; (s = strchr(s, '~')); s += 6)
        for (int i = 0; i < 6; i++) s[i] = NEXT[i] - 1;
}

static int is_mark(const uint8_t *p) {
    for (int i = 0; i < 6; i++)
        if ((p[i] & ~32) != NEXT[i] - 1) return 0;
    return 1;
}

static int left(void) {
    int n = 0;
    mach_vm_address_t at = 0;
    mach_vm_size_t size;
    for (;; at += size) {
        vm_region_basic_info_data_64_t info;
        mach_msg_type_number_t count = VM_REGION_BASIC_INFO_COUNT_64;
        mach_port_t object;
        if (mach_vm_region(mach_task_self(), &at, &size, VM_REGION_BASIC_INFO_64, (vm_region_info_t)&info, &count, &object))
            return n;
        if ((info.protection & 3) != 3) continue;
        for (uint8_t *p = (uint8_t *)at; p + 6 <= (uint8_t *)(at + size); p++) n += is_mark(p);
    }
}

int main(int argc, char **argv) {
    void *lib = argc == 3 ? dlopen(argv[1], RTLD_NOW) : NULL;
    if (!lib) return 1;
    int32_t (*f)(const uint8_t *, size_t, uint8_t *, size_t) = dlsym(lib, "vb_csv_export_logins");
    if (!f) return 2;
    size_t cap = 1 << 24, at = 4;
    uint8_t *in = calloc(cap, 1), *out = calloc(cap, 1);
    uint32_t n = 500;
    memcpy(in, &n, 4);
    for (uint32_t i = 0; i < n; i++) {
        char z[400] = {0};
        memset(z, 'z', i % 390); /* short texts and long ones */
        const char *twice = argv[2][0] == 'b' && i == n - 1 ? ",\"id\":\"1\"" : "";
        char *doc = (char *)in + at + 4;
        uint32_t len = sprintf(doc, DOC, i, z, z, z, z, i % 50, z, z, z, i % 100, z, z, z, twice);
        mark(doc);
        memcpy(in + at, &len, 4);
        at += 4 + len;
    }
    int32_t r = f(in, at, out, argv[2][0] == 's' ? 10 : cap);
    static char copy[7];
    if (argv[2][0] == 'c') strcpy(copy, M), mark(copy);
    memset_s(in, cap, 0, cap);
    memset_s(out, cap, 0, cap);
    printf("%d %d\n", r, left());
}

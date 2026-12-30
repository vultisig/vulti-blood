/* Every text of up to N letters out of those that mean something: all LETTERS^N of them, by both libraries. cc -O2 all.c -ldl -o all; ./all <folder of build.sh> N [part of parts] */
#include <dlfcn.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
typedef int64_t (*looks)(const uint8_t *, size_t, uint8_t *, size_t);
int main(int c, char **v) {
    static const char L[] = "*_~`[]() a!"; static uint8_t a[1 << 16], b[1 << 16]; char f[500]; int k = sizeof L - 1, most = atoi(v[2]), part = c > 4 ? atoi(v[3]) : 0, parts = c > 4 ? atoi(v[4]) : 1;
    snprintf(f, sizeof f, "%s/note-na.so", v[1]); looks x = (looks)dlsym(dlopen(f, RTLD_NOW), "na_looks"); snprintf(f, sizeof f, "%s/note-nb.so", v[1]); looks y = (looks)dlsym(dlopen(f, RTLD_NOW), "nb_looks");
    looks z = (looks)dlsym(dlopen(f, RTLD_NOW), "nb_title"); snprintf(f, sizeof f, "%s/note-na.so", v[1]); looks w = (looks)dlsym(dlopen(f, RTLD_NOW), "na_title");
    uint64_t done = 0, looked = 0;
    for (int n = 1; n <= most; n++) { uint64_t all = 1; for (int i = 0; i < n; i++) all *= k;
        for (uint64_t j = part; j < all; j += parts) { uint8_t t[32]; uint64_t r = j; for (int i = 0; i < n; i++) { t[i] = L[r % k]; r /= k; }
            int64_t p = x(t, n, a, sizeof a), q = y(t, n, b, sizeof b); done++; looked += p > 0;
            if (p != q || p < 0 || memcmp(a, b, p)) { printf("ANOTHER LOOK: %.*s\n", n, t); return 1; }
            p = w(t, n, a, sizeof a), q = z(t, n, b, sizeof b); if (p != q || p < 0 || memcmp(a, b, p)) { printf("ANOTHER TITLE: %.*s\n", n, t); return 1; } } }
    printf("%lu texts the same, %lu of them with a look\n", done, looked);
}

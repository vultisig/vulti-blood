// Test caller for the compiler-generated header. stdin = one binary input.
// stdout = signed result on its own line, then exactly the produced bytes.
#include "frame_probe.h"
#include <assert.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

enum { LIMIT = (1 << 20) + 5 };
static uint8_t input[LIMIT], output[LIMIT + 1];

int main(int argc, char **argv) {
    assert(argc == 3);
    size_t n = fread(input, 1, LIMIT, stdin);
    assert(!ferror(stdin) && getchar() == EOF);
    size_t capacity = strtoul(argv[2], NULL, 10);
    assert(capacity <= LIMIT);
    memset(output, 0xa5, sizeof output);
    (void)blood_thread_enter();
    int32_t result;
#ifdef CHECK_CONSUMER
    if (!strcmp(argv[1], "send")) {
        result = iroh_error_frame(input, n, output, capacity);
    } else if (!strcmp(argv[1], "error")) {
        result = iroh_error_reason(input, n, output, capacity);
    } else
#endif
    {
        assert(!strcmp(argv[1], "encode") || !strcmp(argv[1], "decode"));
        result = iroh_frame(!strcmp(argv[1], "encode"), input, n, output, capacity);
    }
    assert(!blood_last_trap_code());
    blood_thread_leave();
    size_t used = result > 0 ? (size_t)result : 0;
    assert(used <= capacity);
    for (size_t i = used; i <= capacity; ++i) assert(output[i] == 0xa5);
    printf("%d\n", result);
    assert(fwrite(output, 1, used, stdout) == used);
    return 0;
}

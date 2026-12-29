#!/bin/bash
# Synthetic Windows session events. Interrupt the next queue lock/unlock
# boundary deterministically, without racing a real session or clock.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
t=$(mktemp -d)
trap 'rm -r "$t"' EXIT
ulimit -c 0
src=${SOURCE:-$here/../../windows/ui_shell/c/system.c}
cat > "$t/test.c" <<'C'
#include <stdint.h>
#include <assert.h>
#include <stddef.h>
typedef int SRWLOCK;
typedef intptr_t LONG_PTR;
typedef void *HANDLE;
#define SRWLOCK_INIT 0
static void (*before)(void), (*after)(void);
static int done, rings, locked, posted, joined;
static HANDLE ack = (HANDLE)(uintptr_t)1, bell = (HANDLE)(uintptr_t)2;
static void run(void (**hook)(void)) {
    void (*f)(void) = *hook; *hook = NULL;
    if (f) f();
}
static void AcquireSRWLockExclusive(SRWLOCK *lock) {
    run(&before); assert(!locked && !*lock); locked = *lock = 1;
}
static void ReleaseSRWLockExclusive(SRWLOCK *lock) {
    assert(locked && *lock); locked = *lock = 0; run(&after);
}
static void ResetEvent(HANDLE h) { assert(h == ack); done = 0; }
static void SetEvent(HANDLE h) {
    if (h == ack) done = 1;
    else { assert(h == bell && !locked); rings++; }
}
#define WM_CLOSE 16
static HANDLE g_lock_window;
static void PostMessageW(HANDLE h, int m, int w, int l) {
    assert(!locked && h == g_lock_window && m == WM_CLOSE && !w && !l); posted++;
}
static void WaitForSingleObject(HANDLE h, unsigned ms) {
    assert(!locked && h != ack && ms == 2000); joined++;
}
static void CloseHandle(HANDLE h) { assert(!locked && h != ack && joined); }
C
sed -n '/^enum { SLEEP =/,/^}/p; /^int32_t vw_lock_next(/,$p' "$src" >> "$t/test.c"
# Include the actual enqueue call site, including any preceding reset.
echo 'static void send(int e) {' >> "$t/test.c"
sed -n '/^static LRESULT CALLBACK lock_proc(/,/^}/ { /heard(e);/p; }' "$src" >> "$t/test.c"
cat >> "$t/test.c" <<'C'
}
static void check_empty(void) { assert(!vw_lock_next() && done); }
static void suspend(void) { send(SLEEP); }
static void consume(void) {
    assert(!done && vw_lock_next() == SLEEP && !done);
    check_empty();
}
int main(void) {
    g_dealt = ack; g_lock_bell = 2;
    check_empty();
    // The window thread checks an empty queue just before the producer takes it.
    before = check_empty; suspend(); consume();
    // A suspension arrives the moment an empty check releases the queue.
    after = suspend; assert(!vw_lock_next()); consume();
    assert(rings == 2);
    for (int i = 0; i < 16; i++) send(i % 2 ? OTHER_ACCOUNT : SCREEN_LOCKED);
    suspend();
    assert(!done && rings == 19 && g_count == 16);
    for (int i = 0; i < 16; i++) {
        assert(vw_lock_next() == (i % 2 ? OTHER_ACCOUNT : SCREEN_LOCKED));
        assert(!done);
    }
    check_empty();
    suspend();
    g_lock_window = (HANDLE)(uintptr_t)3; g_lock_thread = (HANDLE)(uintptr_t)4;
    vw_lock_end();
    assert(posted == 1 && joined == 1 && !g_lock_thread && !done);
    consume();
}
C
"${CC:-cc}" -std=c17 -Wall -Wextra -Werror "$t/test.c" -o "$t/test"
"$t/test"
echo "Windows session queue and acknowledgement passed"

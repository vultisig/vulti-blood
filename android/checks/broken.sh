#!/bin/sh
# broken.sh VULTI CORE REPLAY OUT RECORD...     the bindings with one mistake at a time, each of which the records must catch. TESTS ONLY.
# REPLAY: replay.c, built. RECORD: what twin.c wrote with TWIN_RECORD: of Cases.kt, and of parts of the engine test, which get as far as a session.
set -eu
here=$(cd "$(dirname "$0")" && pwd) v=$1 core=$2 replay=$3; mkdir -p "$4"; w=$(cd "$4" && pwd); shift 4; records=$*
one() {    # NAME FILE WAS IS: WAS is there exactly once
    d=$w/$1; rm -rf "$d"; cp -r "$here/../bindings" "$d"
    python3 - "$d/$2" "$3" "$4" <<'P'
import sys
f, was, now = sys.argv[1:]; s = open(f).read()
assert s.count(was) == 1, (was, s.count(was)); open(f, 'w').write(s.replace(was, now))
P
    "$d/build.sh" "$v" "$core" "$d/out.so" > "$d/build.txt" 2>&1 || { echo "$1: does not build: $(grep -m1 error "$d/build.txt")"; return 0; }
    r=0; : > "$d/said.txt"; for x in $records; do TWIN_SAY=1 timeout 120 "$replay" "$d/out.so" "$x" >> "$d/said.txt" 2>&1 || r=$?; done
    n=$(grep -c '^WRONG' "$d/said.txt" || true)
    if grep -q '^NOT WIPED' "$d/said.txt"; then echo "$1: caught, first: $(grep -m1 '^NOT WIPED' "$d/said.txt" | sed 's/:.*bindings/: bindings/;s#/[^ ]*/##')"
    elif [ "$n" -gt 0 ]; then echo "$1: caught, first: $(grep -m1 '^WRONG' "$d/said.txt" | cut -c1-120)"
    elif [ "$r" -ne 0 ]; then echo "$1: caught, the program stopped with $r"
    else echo "$1: NOT CAUGHT"; fi
    rm -rf "$d/out.so" "$d/out.so.build"
}
all() {
    one enum-number vu.c 'if (CASES[t->a + c].tag == n) { put32(o, c + 1u); return 1; } return 0;' 'if (CASES[t->a + c].tag == n) { put32(o, c); return 1; } return 0;'
    one enum-in vu.c '*i->w++ = CASES[t->a + n - 1].tag; return 1;' '*i->w++ = (uint8_t)n; return 1;'
    one long-in-order vu.c 'v = __builtin_bswap64(v); i->r += 8;' 'i->r += 8;'
    one unread-tail vu.c 'int ok = in(&i, type) && i.r == i.end;' 'int ok = in(&i, type);'
    one bool-loose vu.c 'case T_BOOL: NEED(1); if (*i->r > 1) return 0; /* fall through */' 'case T_BOOL: /* fall through */'
    one none-as-panic vu.c 'if (got == -1 && f->nil) return R_NONE;' ''
    one no-second-try vu.c '(got = f->fn(s, x, t->p, t->room)) == -2 && t->room < INT32_MAX' '(got = f->fn(s, x, t->p, t->room)) == -2 && t->room < 1'
    one session-order calls.c 'add(&b, &h, 8); buf_free(got); got = b;' 'Buf c = buf_new(b.len); add(&c, &h, 8); add(&c, b.data, b.len - 8); buf_free(b); buf_free(got); got = c;'
    one health-notes calls.c 'SPAN(out, at, E_ID, E_NOTES); SPAN(out, at, E_CREATED, E_FILE);' 'SPAN(out, at, E_ID, E_NOTES); SPAN(out, at, E_CREATED, E_DELETED); SPAN(out, at, E_UPDATED, E_DELETED);'
    one health-code calls.c '*at[E_TOTP] || *at[E_OWNER_CODE]' '*at[E_TOTP]'
    one asks-again calls.c 'if (!whole) break;' '(void)whole;'
    one refusal-lost calls.c 'add8(&a.frame, a.why.data != 0);' 'add8(&a.frame, 0); if (a.why.data) { buf_free(a.why); a.why = NOTHING; }'
    one seed-first calls.c 'else if (bad_point(point, st)) {}' 'else if (0 && bad_point(point, st)) {}'
    one refusal-words calls.c '"handshake failed",' '"the handshake failed",'
    one second-half-text calls.c 'if (more) s[k++] = *more; s[k] = str(a.frame);' 'if (more) s[k++] = s[0]; s[k] = str(a.frame);'
    one id-kept calls.c 'if (h) OBJ(h)->identity = id; else IDENTITIES.drop(id);' 'IDENTITIES.drop(id);'
    # What is left in a block given back: each block is looked at.
    export CFLAGS="-Wno-unused-function -include $here/wiped.h"
    one no-wipe-buffer vu.c 'if (b.data) { wipe(b.data, b.len ? b.len : b.capacity);' 'if (b.data) {'
    one no-wipe-answer vu.c 'Thread *t = thread(); wipe(t->p, n);' 'Thread *t = thread(); (void)n;'
}
all

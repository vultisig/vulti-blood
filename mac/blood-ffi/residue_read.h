/* This process's memory for the searches of residue*.c, a piece at a time and without a fault.
 *
 * A range that /proc/self/maps names can be gone before its bytes are read: the library's idle threads end by themselves, and their stacks go.
 * A search that read it where it lay ended by a signal, in the search and not in the library (arm64, 2 of 12 runs and 1 of 12). So the system
 * copies each piece and says when there is nothing: through a pipe, on Windows ReadProcessMemory. Pages that went are counted, and told on
 * stderr at the end: what is gone holds no copy. Any other refusal ends the program with 3, since then it has not looked everywhere.
 *
 *   for (mem(a, b); mem_next();) for (size_t j = 0; j < m.n; j++) ...      m.q + j: 16 bytes at least, copied from m.p + j
 *
 * The copy lies in a mapping of its own that no search looks into. `m` is static and the functions are never made part of the search: it runs on the
 * stack that a call has just left, and each word more of its own frame is a word less that it can find something in. */
#ifndef RESIDUE_READ_H
#define RESIDUE_READ_H
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#ifndef _WIN32
#include <errno.h>
#include <fcntl.h>
#include <sys/mman.h>
#include <unistd.h>
#endif

enum { MEM_PAGE = 4096, MEM_STEP = 15 * MEM_PAGE, MEM_MORE = 15 };      /* a pipe holds 16 pages; MORE: what 16 bytes reach into the next piece */
#define MEM_APART __attribute__((noinline))
static struct { uintptr_t at, end; const uint8_t *p, *q; size_t n; } m;
static uint8_t *mem_copy; static unsigned long long mem_gone;
static void mem_no(const char *why) { printf("the search cannot read the memory: %s\n", why); fflush(stdout); _Exit(3); }
static void mem_tell(void) { fprintf(stderr, "gone: %llu pages ended between the list of the memory and their turn\n", mem_gone); }

/* As many of the n bytes at `from` as are there. */
#ifdef _WIN32
static size_t mem_lift(uintptr_t from, size_t n) {
    SIZE_T got = 0;
    if (ReadProcessMemory(GetCurrentProcess(), (void *)from, mem_copy, n, &got)) return got;
    DWORD e = GetLastError(); if (e != ERROR_PARTIAL_COPY && e != ERROR_NOACCESS && e != ERROR_INVALID_ADDRESS) mem_no("ReadProcessMemory");
    return 0;
}
static void *mem_room(size_t n) { return VirtualAlloc(0, n, MEM_COMMIT | MEM_RESERVE, PAGE_READWRITE); }
#else
static size_t mem_lift(uintptr_t from, size_t n) {
    static int ends[2] = {-1, -1}; size_t got = 0;
    if (ends[0] < 0 && (pipe(ends) || fcntl(ends[1], F_SETFL, O_NONBLOCK))) mem_no("pipe");
    while (got < n) {
        ssize_t w = write(ends[1], (void *)(from + got), n - got);
        if (w < 0 && errno == EINTR) continue;
        if (w < 0 && errno != EFAULT) mem_no("write");
        if (w <= 0) break;
        while (w > 0) { ssize_t r = read(ends[0], mem_copy + got, (size_t)w); if (r < 0 && errno == EINTR) continue; if (r <= 0) mem_no("read"); w -= r; got += (size_t)r; }
    }
    return got;
}
/* Shared, so that it is a line of its own in the list and never one with the heap. */
static void *mem_room(size_t n) { void *p = mmap(0, n, PROT_READ | PROT_WRITE, MAP_SHARED | MAP_ANONYMOUS, -1, 0); return p == MAP_FAILED ? 0 : p; }
#endif

static MEM_APART void mem(uintptr_t a, uintptr_t b) {
    if (!mem_copy && !(mem_copy = mem_room(MEM_STEP + MEM_PAGE))) mem_no("no room");
    m.at = (uintptr_t)mem_copy >= a && (uintptr_t)mem_copy < b ? b : a; m.end = b; m.n = 0;
}
static MEM_APART int mem_next(void) {
    while (m.at < m.end) {
        size_t left = m.end - m.at, step = left < MEM_STEP ? left : MEM_STEP, want = left < step + MEM_MORE ? left : step + MEM_MORE, got = mem_lift(m.at, want);
        if (got < want) {      /* something of it went: page by page */
            step = left < MEM_PAGE ? left : MEM_PAGE; want = left < step + MEM_MORE ? left : step + MEM_MORE; got = mem_lift(m.at, want);
            if (got < step) got = mem_lift(m.at, step);
            if (got < step) { if (!mem_gone++) atexit(mem_tell); m.at += step; continue; }
        }
        m.p = (const uint8_t *)m.at; m.q = mem_copy; m.n = got < 16 ? 0 : got - 15 < step ? got - 15 : step; m.at += step;
        if (m.n) return 1;
    }
    if (mem_copy) { memset(mem_copy, 0, MEM_STEP + MEM_PAGE); __asm__ __volatile__("" : : "r"(mem_copy) : "memory"); }
    return 0;
}
#endif

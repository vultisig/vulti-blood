// read.exe      what Windows' reader of cards (c/pictures.c, vp_words) leaves in this program's memory of a page: a card's lines, and a row of points that lies nowhere else.
// Built with LEAVES it wipes nothing, and has to leave some, or this looks in the wrong places. Needs a language pack that reads; without one it says so and proves nothing.
#define WIN32_LEAN_AND_MEAN
#define COBJMACROS
#define CINTERFACE
#include <windows.h>
#include <stdio.h>
#ifdef LEAVES
#undef SecureZeroMemory
#define SecureZeroMemory(p, n) ((void)(p), (void)(n))
#endif
#include "pictures.c"
enum { W = 1200, H = 240, ROW = 48 };
static const wchar_t *const lines_[2] = { L"AMBER LANTERN", L"4000 1234 5678" };
static unsigned char point(int i) { return (unsigned char)(0x55 + (i * 73 + i * i * 29) % 61); }
// Neither is ever whole in this program but where it was put: each is asked for point by point.
static bool points_at(const unsigned char *p) { for (int i = 0; i < ROW; i++) if (p[i] != point(i)) return false; return true; }
static bool word_at(const unsigned char *p, const char *odd) { for (int i = 0; odd[i]; i++) if (p[2 * i] != (unsigned char)(odd[i] ^ 7) || p[2 * i + 1]) return false; return true; }
static void look(int *points, int *words) {
    MEMORY_BASIC_INFORMATION m; *points = *words = 0; char here;
    for (unsigned char *a = NULL; VirtualQuery(a, &m, sizeof m); a = (unsigned char *)m.BaseAddress + m.RegionSize) {
        if (m.State != MEM_COMMIT || m.Type == MEM_IMAGE || (m.Protect & (PAGE_GUARD | PAGE_NOACCESS)) || !(m.Protect & (PAGE_READWRITE | PAGE_READONLY | PAGE_WRITECOPY))) continue;
        unsigned char *b = m.BaseAddress; if ((unsigned char *)&here >= b && (unsigned char *)&here < b + m.RegionSize) continue;
        // Another thread of Windows' may give a page back meanwhile: ReadProcessMemory says so, and a look by hand would end the program.
        static unsigned char part[1 << 16]; for (size_t at = 0; at < m.RegionSize; at += sizeof part - ROW) { SIZE_T n = 0; size_t want = min(sizeof part, m.RegionSize - at);
            if (!ReadProcessMemory(GetCurrentProcess(), b + at, part, want, &n)) continue;
            for (size_t i = 0; i + ROW <= n; i++) { if (part[i] == point(0) && points_at(part + i)) ++*points; if (part[i] == 'A' && word_at(part + i, "FJEBU")) ++*words; } }
        memset(part, 0, sizeof part); if (!m.RegionSize) break;
    }
}
int main(void) {
    setvbuf(stdout, NULL, _IONBF, 0); BITMAPINFO i = { .bmiHeader = { sizeof(BITMAPINFOHEADER), W, -H, 1, 32, BI_RGB } }; void *bits = NULL; HDC d = CreateCompatibleDC(NULL); HBITMAP b = CreateDIBSection(d, &i, DIB_RGB_COLORS, &bits, NULL, 0); SelectObject(d, b);
    RECT all = { 0, 0, W, H }; FillRect(d, &all, GetStockObject(WHITE_BRUSH)); HFONT f = CreateFontW(-64, 0, 0, 0, FW_NORMAL, 0, 0, 0, DEFAULT_CHARSET, 0, 0, ANTIALIASED_QUALITY, 0, L"Segoe UI"); SelectObject(d, f);
    for (int k = 0; k < 2; k++) TextOutW(d, 40, 20 + 90 * k, lines_[k], (int)wcslen(lines_[k])); GdiFlush();
    unsigned char *g = malloc(W * H), *out = calloc(1, 65536); for (int k = 0; k < W * H; k++) g[k] = ((unsigned char *)bits)[4 * k]; for (int k = 0; k < ROW; k++) g[W * (H - 4) + 40 + k] = point(k);
    // What drew the page may keep the words too: those are not the reader's.
    int before, none; look(&none, &before);
    uint64_t n = vp_words(g, W * H, W, H, 60000, 512, out, 65536); bool read = false; for (uint64_t k = 0; k + 5 <= n; k++) read |= !memcmp(out + k, "AMBER", 5);
    volatile unsigned char *v = g; for (int k = 0; k < W * H; k++) v[k] = 0; v = out; for (int k = 0; k < 65536; k++) v[k] = 0;
    if (!n) { printf("none no language pack here reads, or it failed: nothing is shown\n"); return 3; }
    // At once, and when Windows' threads have let go of theirs.
    int points, words, p2, w2; look(&points, &words); Sleep(2000); look(&p2, &w2); points = max(points, p2); words = max(max(words, w2) - before, 0);
    printf("%s it read %llu bytes%s; left of the page: %d times its row of points, %d times a word of it\n", read ? "read" : "FAIL", (unsigned long long)n, read ? "" : ", and not the words that stand there", points, words);
    return read ? (points || words ? 1 : 0) : 2;
}

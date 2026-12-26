// The guard of the toolkit's ui_secret.h over a file, UITRAP_CLIP: line one the mark, then the text.
#define _GNU_SOURCE 1
#include "ui_secret.h"
extern char **environ;
static void put(const char *mark, const char *text) {
    FILE *f = fopen(getenv("UITRAP_CLIP"), "w");
    if (!f) return;
    fprintf(f, "%s\n%s\n", mark, text);
    fclose(f);
}
bool ui_clip_has_mark(const char *mark) {
    char line[128] = {0};
    FILE *f = fopen(getenv("UITRAP_CLIP"), "r");
    if (!f) return false;
    bool ok = fgets(line, sizeof line, f) && !strncmp(line, mark, strlen(mark));
    fclose(f);
    return ok;
}
void ui_clip_clear(void) { put("", ""); }
uint64_t uitrap_copy(uint64_t ms);
void uitrap_stay(void);
uint64_t uitrap_copy(uint64_t ms) {
    char mark[UI_CLIP_MARK_CAP], exe[4096] = {0};
    if (!ui_clip_new_mark(mark) || readlink("/proc/self/exe", exe, sizeof exe - 1) <= 0) return 0;
    if (getenv("UITRAP_NO_GUARD")) { put(mark, "test-value"); return 1; } // The broken copy.
    if (!ui_clip_guard_start(exe, mark, ms, environ)) return 0;
    put(mark, "test-value");
    ui_clip_guard_settle(mark);
    return 1;
}
void uitrap_stay(void) { for (;;) sleep(60); }
uint64_t uitrap_how(void);
uint64_t uitrap_how(void) {
    const char *h = getenv("UITRAP_HOW");
    return !h || !strcmp(h, "return") ? 0 : !strcmp(h, "stay") ? 1 : 7;
}

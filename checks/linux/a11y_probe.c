// The toolkit's AT-SPI adapter (pkg/ui/linux/a11y_linux.c) alone, given trees line by line. Built and driven by a11y.py. Test words alone.
#include "ui_linux.h"
#include <stdio.h>
static void act(void *ctx, uint32_t action, uint64_t node) { (void)ctx; printf("act %u %llu\n", action, (unsigned long long)node); }
static void place(void *ctx, UiLinuxA11yPlace *out) { (void)ctx; *out = (UiLinuxA11yPlace){ .x = 100, .y = 50, .w = 400, .h = 300, .scale = 2 }; }
static UiA11yNode nodes[4096];
static uint64_t gone[256];
static uint8_t text[1u << 20];
int main(void) {
    setvbuf(stdout, NULL, _IOLBF, 0);
    UiLinuxA11y *a = ui_linux_a11y_create("Probe", (UiLinuxA11yHost){ .act = act, .place = place });
    if (!a) { puts("none"); return 1; }
    uint32_t n = 0, g = 0, at = 0;
    char line[4096];
    while (fgets(line, sizeof line, stdin)) {
        unsigned long long id, up, focus; unsigned role, flags, more, level, pos, set; float x, y, w, h; int skip = 0;
        line[strcspn(line, "\n")] = 0;
        if (sscanf(line, "node %llu %llu %u %u %u %u %u %u %f %f %f %f %n", &id, &up, &role, &flags, &more, &level, &pos, &set, &x, &y, &w, &h, &skip) >= 12) {
            // label|value|help|tag, with \xHH for a byte
            UiA11yNode *k = &nodes[n++];
            *k = (UiA11yNode){ .id = id, .parent = up, .role = (uint8_t)role, .flags = (uint8_t)flags, .actions = (uint16_t)more, .level = level, .pos_in_set = pos, .set_size = set, .x = x, .y = y, .w = w, .h = h };
            uint32_t *to[4][2] = { { &k->label_at, &k->label_len }, { &k->value_at, &k->value_len }, { &k->help_at, &k->help_len }, { &k->tag_at, &k->tag_len } };
            const char *p = line + skip;
            for (int i = 0; i < 4; i++) {
                *to[i][0] = at;
                for (; *p && *p != '|'; p++) {
                    unsigned b;
                    if (p[0] == '\\' && p[1] == 'x' && sscanf(p + 2, "%2x", &b) == 1) { text[at++] = (uint8_t)b; p += 3; } else text[at++] = (uint8_t)*p;
                }
                *to[i][1] = at - *to[i][0];
                if (*p) p++;
            }
        } else if (sscanf(line, "gone %llu", &id) == 1) gone[g++] = id;
        else if (sscanf(line, "go %llu", &focus) == 1) { printf("went %d\n", ui_linux_a11y_update(a, nodes, n, gone, g, text, at, focus, true)); n = g = at = 0; }
        else if (strncmp(line, "say ", 4) == 0) printf("said %d\n", ui_linux_a11y_announce(a, (const uint8_t *)line + 4, strlen(line + 4), true));
        else if (strncmp(line, "active ", 7) == 0) { ui_linux_a11y_active(a, line[7] == '1'); puts("ok"); }
        else if (strcmp(line, "end") == 0) break;
    }
    ui_linux_a11y_destroy(a);
    puts("ended");
    return 0;
}

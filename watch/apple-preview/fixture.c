// Synthetic UI records only, using Blood's generated calling convention.
#include <assert.h>
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include "watch.h"

int main(void) {
    float frame[512];
    uint8_t text[256];
    const char *title[] = {"", "Ready", "Help Test Phone unlock?", "Unlocked", "Code sent"};
    for (uint32_t mode = 1; mode <= 4; mode++) {
        uint32_t n = vulti_watch_preview_draw(mode, 178, 200, 1, frame, 512, text, 256);
        assert(n > 0 && n <= 31);
        assert(frame[0] == 200 && frame[1] > 0 && frame[1] <= 256);
        assert(frame[2] >= 0 && frame[3] > 0 && frame[2] + frame[3] == frame[4]);
        assert(frame[5] >= 0 && frame[4] + frame[5] == frame[1]);
        char spoken[64];
        snprintf(spoken, sizeof(spoken), "%s%s", title[mode], mode == 2 ? "" : " Preview");
        assert(frame[3] == strlen(spoken) && !memcmp(text + (size_t)frame[2], spoken, strlen(spoken)));
        if (mode == 2) {
            assert(frame[5] == 6 && !memcmp(text + (size_t)frame[4], "Accept", 6));
            assert(vulti_watch_preview_tap(mode, 178, 200, 1, frame[6], frame[7]));
        } else {
            assert(frame[5] == 0 && frame[6] == 0 && frame[7] == 0);
        }
        int buttons = 0, labels = 0;
        for (uint32_t k = 1; k <= n; k++) {
            float *r = frame + k * 16;
            for (int j = 0; j < 16; j++) assert(isfinite(r[j]));
            assert(r[0] >= 1 && r[0] <= 5);
            if (r[0] == 5) {
                assert(r[12] >= 0 && r[13] > 0 && r[12] + r[13] <= frame[1]);
                if (r[13] == strlen(title[mode]) &&
                    !memcmp(text + (size_t)r[12], title[mode], (size_t)r[13])) labels++;
            }
            if (r[0] == 1 && r[5] > 0) {
                buttons++;
                assert(mode == 2);
                assert(vulti_watch_preview_tap(mode, 178, 200, 1, r[1]+r[3]/2, r[2]+r[4]/2));
            }
        }
        assert(labels == 1 && buttons == (mode == 2));
        assert(!vulti_watch_preview_tap(mode, 178, 200, 1, NAN, 110));
    }
    puts("4 synthetic watch frames and hit tests passed");
    return 0;
}

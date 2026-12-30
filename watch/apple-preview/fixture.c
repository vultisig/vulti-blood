// Synthetic UI records only, using Blood's generated calling convention.
#include <assert.h>
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include "watch.h"

static void check_size(float width, float height, float scale) {
    float frame[512];
    uint8_t text[256];
    const char *title[] = {"", "Ready", "Help Test Phone unlock?", "Unlocked", "Code sent"};
    for (uint32_t mode = 1; mode <= 4; mode++) {
        uint32_t n = vulti_watch_preview_draw(mode, width, height, scale, frame, 512, text, 256);
        assert(n > 0 && n <= 31);
        assert(isfinite(frame[0]) && frame[0] >= height && frame[1] > 0 && frame[1] <= 256);
        assert(frame[2] >= 0 && frame[3] > 0 && frame[2] + frame[3] == frame[4]);
        assert(frame[5] >= 0 && frame[4] + frame[5] == frame[1]);
        for (int i = 1; i < 6; i++) assert(floorf(frame[i]) == frame[i]);
        char spoken[64];
        snprintf(spoken, sizeof(spoken), "%s%s", title[mode], mode == 2 ? "" : " Preview");
        assert(frame[3] == strlen(spoken) && !memcmp(text + (size_t)frame[2], spoken, strlen(spoken)));
        if (mode == 2) {
            assert(frame[5] == 6 && !memcmp(text + (size_t)frame[4], "Accept", 6));
            // The crown scrolls content, so the center can lie below the viewport.
            assert(fabsf(frame[6] - width / 2) < 0.01f);
            assert(frame[7] >= 28 && frame[7] + 28 <= frame[0] + 0.01f);
            assert(vulti_watch_preview_tap(mode, width, height, scale, frame[6], frame[7]));
            assert(!vulti_watch_preview_tap(mode, width, height, scale, frame[6], frame[7] - 30));
        } else {
            assert(!vulti_watch_preview_tap(mode, width, height, scale, width / 2, height / 2));
            assert(frame[5] == 0 && frame[6] == 0 && frame[7] == 0);
        }
        int buttons = 0, labels = 0;
        for (uint32_t k = 1; k <= n; k++) {
            float *r = frame + k * 16;
            for (int j = 0; j < 16; j++) assert(isfinite(r[j]));
            assert(r[0] >= 1 && r[0] <= 5);
            if (r[0] == 5) {
                assert(r[1] >= 0 && r[2] >= 0 && r[3] > 0 && r[4] > 0);
                assert(r[1] + r[3] <= width + 0.01f && r[2] + r[4] <= frame[0] + 0.01f);
                assert(r[12] >= 0 && r[13] > 0 && r[12] + r[13] <= frame[2]);
                assert(floorf(r[12]) == r[12] && floorf(r[13]) == r[13]);
                if (r[13] == strlen(title[mode]) &&
                    !memcmp(text + (size_t)r[12], title[mode], (size_t)r[13])) labels++;
            }
            if (r[0] == 1 && r[5] > 0) {
                buttons++;
                assert(mode == 2);
                assert(r[3] == 56 && r[4] == 56);
                assert(fabsf(r[1] + 28 - frame[6]) < 0.01f);
                assert(fabsf(r[2] + 28 - frame[7]) < 0.01f);
            }
        }
        assert(labels == 1 && buttons == (mode == 2));
        assert(!vulti_watch_preview_tap(mode, width, height, scale, NAN, 110));
    }
}

// The ABI passes both strings with explicit byte counts. No pairing or
// approval channel is involved. Check the high half of the revision too.
static void check_local(float width, float height, float scale) {
    float frame[512];
    uint8_t text[1024];
    const uint64_t revision = UINT64_C(0x100000001);
    const uint8_t ask[] = "Testgerät entsperren?";
    const uint8_t accept[] = "Bestätigen";
    const uint8_t ready[] = "Prêt";
    const uint8_t version[] = "v123";
    uint32_t n = vulti_watch_preview_present(2, revision, width, height, scale,
        ask, sizeof ask - 1, accept, sizeof accept - 1, frame, 512, text, sizeof text);
    assert(n > 0 && n <= 31 && frame[0] >= height && frame[1] <= sizeof text);
    assert(frame[3] == sizeof ask - 1 && !memcmp(text + (size_t)frame[2], ask, sizeof ask - 1));
    assert(frame[5] == sizeof accept - 1 && !memcmp(text + (size_t)frame[4], accept, sizeof accept - 1));
    float x = frame[6], y = frame[7];
    assert(fabsf(x - width / 2) < 0.01f && y >= 28 && y + 28 <= frame[0] + 0.01f);
    assert(vulti_watch_preview_request(revision, revision, 2, width, height, scale,
        ask, sizeof ask - 1, accept, sizeof accept - 1, x, y));
    assert(!vulti_watch_preview_request(1, revision, 2, width, height, scale,
        ask, sizeof ask - 1, accept, sizeof accept - 1, x, y));
    assert(!vulti_watch_preview_request(revision, revision, 2, width, height, scale,
        ask, sizeof ask - 1, accept, sizeof accept - 1, x, y - 30));
    n = vulti_watch_preview_present(1, revision, width, height, scale,
        ready, sizeof ready - 1, version, sizeof version - 1, frame, 512, text, sizeof text);
    assert(n > 0 && n <= 31 && frame[5] == 0 && frame[6] == 0 && frame[7] == 0);
    const char label[] = "Prêt v123";
    assert(frame[3] == sizeof label - 1 && !memcmp(text + (size_t)frame[2], label, sizeof label - 1));
    assert(!vulti_watch_preview_request(revision, revision, 1, width, height, scale,
        ready, sizeof ready - 1, version, sizeof version - 1, x, y));
}

// Exercise both copies of a maximum-size localized label. Paint and
// VoiceOver share the buffer. Only the question has a request target.
static void check_full_labels(float width, float height, float scale) {
    uint8_t title[256], detail[128], text[1024];
    float frame[512];
    for (size_t j = 0; j < sizeof title; j += 2) {
        title[j] = 0xc3;
        title[j+1] = 0xa9;
    }
    memset(detail, 'A', sizeof detail);
    for (uint32_t mode = 1; mode <= 4; ++mode) {
        uint64_t rev = UINT64_C(0x100000000) + mode;
        assert(!vulti_watch_preview_present(mode, rev, width, height, scale,
            title, sizeof title, detail, sizeof detail, frame, 512, text, 256));
        uint32_t n = vulti_watch_preview_present(mode, rev, width, height, scale,
            title, sizeof title, detail, sizeof detail, frame, 512, text, sizeof text);
        assert(n && n <= 31 && frame[1] > 256 && frame[1] <= sizeof text);
        size_t start = (size_t)frame[2];
        assert(start + sizeof title + sizeof detail + (mode != 2) == (size_t)frame[1]);
        assert(!memcmp(text + start, title, sizeof title));
        if (mode != 2) assert(text[start + sizeof title] == ' ');
        assert(!memcmp(text + start + sizeof title + (mode != 2), detail, sizeof detail));
        assert(frame[5] == (mode == 2 ? sizeof detail : 0));
        float x = frame[6], y = frame[7];
        assert(!vulti_watch_preview_request(rev, rev+1, mode, width, height, scale,
            title, sizeof title, detail, sizeof detail, x, y));
        assert(vulti_watch_preview_request(rev, rev, mode, width, height, scale,
            title, sizeof title, detail, sizeof detail, x, y) == (mode == 2));
    }
}

int main(void) {
    const float sizes[][2] = {
        {56, 56}, {100, 96}, {120, 100}, {136, 140}, {156, 164}, {162, 176},
        {178, 200}, {184, 209}, {198, 216}, {205, 231}, {178.5f, 171.75f}
    };
    const float scales[] = {0.8f, 1, 1.2f, 1.6f, 2};
    size_t count = 0;
    for (size_t i = 0; i < sizeof sizes / sizeof *sizes; i++) {
        for (size_t j = 0; j < sizeof scales / sizeof *scales; j++) {
            check_size(sizes[i][0], sizes[i][1], scales[j]);
            check_local(sizes[i][0], sizes[i][1], scales[j]);
            check_full_labels(sizes[i][0], sizes[i][1], scales[j]);
            count += 10;
        }
    }
    printf("%zu synthetic watch frames and hit tests passed\n", count);
    return 0;
}

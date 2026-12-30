// Hands a list of entries to the library's calls that take one, for pieces.sh. Everything of its own is static: what is freed is the library's.
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include "vb_mac.h"

static uint8_t frame[1 << 20], facts[1 << 20], out[1 << 22], *in = frame;
static size_t n;
static void text(const void *s, size_t len) { for (int i = 0; i < 4; i++) in[n++] = (uint8_t)(len >> 8 * i); memcpy(in + n, s, len); n += len; }
static void zeros(size_t k) { memset(in + n, 0, k); n += k; }
// These 15 bytes again and again; the last one says whose.
static uint8_t long_[900];
static const void *secret(char who) { for (size_t i = 0; i < sizeof long_; i++) long_[i] = (uint8_t)(i % 15 == 14 ? who : "a secret #@qW7"[i % 15]); return long_; }

static int bad;
static void say(const char *what, int32_t got) { printf("%s: %d\n", what, got); if (got < 0) bad = 1; }

int main(void) {
    const uint8_t none[4] = {0};
    in[0] = 40; n = 4;
    for (int i = 0; i < 40; i++) {
        char id[8], host[32]; int a = snprintf(id, sizeof id, "0c%02d", i), h = snprintf(host, sizeof host, "site%d.example", i);
        text(id, (size_t)a); text(host, (size_t)h); text("ada", 3);
        // Every other one has a short password, and every third a note: an entry comes after one that is unlike it.
        if (i % 2) text("short", 5); else text(secret('B'), sizeof long_);
        if (i % 3) text("", 0); else text(secret('C'), sizeof long_);
        zeros(1); in[n++] = (uint8_t)(i + 1); zeros(7); in[n++] = (uint8_t)(i + 1); zeros(7);
        zeros(1 + 3 + 1 + 4 + 1 + 1 + 1 + 8 + 1 + 1 + 4 + 4 + 4 + 4 + 1);
    }
    const size_t whole = n;
    // The password health's own, shorter form of an entry (entries_of in mac.blood).
    in = facts; in[0] = 40; n = 4;
    for (int i = 0; i < 40; i++) {
        char id[8], host[32]; int a = snprintf(id, sizeof id, "0c%02d", i), h = snprintf(host, sizeof host, "site%d.example", i);
        text(id, (size_t)a); text(host, (size_t)h); text("ada", 3);
        if (i % 2) text("short", 5); else text(secret('B'), sizeof long_);
        zeros(8 + 8 + 1 + 8 + 1 + 1 + 1 + 1);
    }
    const size_t few = n;
    in = frame; n = whole;
    for (int round = 0; round < 3; round++) {
        say("password_health", vb_mac_password_health(facts, few, 1800000000, none, 4, none, 4, out, sizeof out));
        say("breach_prefixes", vb_mac_breach_prefixes(facts, few, out, sizeof out));
        say("shareable_kinds", vb_mac_shareable_kinds(in, n, out, sizeof out));
        say("logins_csv", vb_mac_logins_csv(in, n, out, sizeof out));
        say("quick_key_operations", vb_mac_quick_key_operations(in, n, out, sizeof out));
        say("quick_find_in_entries_ranked", vb_mac_quick_find_in_entries_ranked(in, n, none, 4, (const uint8_t *)"site7", 5, out, sizeof out));
        say("passkey_folds", vb_mac_passkey_folds(in, n, out, sizeof out));
        say("passkey_identities", vb_mac_passkey_identities(in, n, out, sizeof out));
    }
    return bad;
}

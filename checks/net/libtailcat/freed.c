/* The C interface as an app uses it, for freed.py: a server and a client in one program, linked with libtailcat.a. Its own copies of the secrets
 * are wiped before they are freed. freed CONFIG_FILE REGION_FILE NEAREST: CONFIG_FILE has {"key":...,"preshared_key":...,"region":...}. */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "tailcat.h"

static void need(int32_t s, const char *what, char *e) { if (s != TC_OK) { fprintf(stderr, "%s: %d %s\n", what, s, e ? e : ""); exit(1); } }
static void wiped(char *p) { volatile char *q = p; for (size_t n = strlen(p); n--; ) q[n] = 0; free(p); }

int main(int argc, char **argv) {
    char *e = NULL, *info = NULL, *config = calloc(1, 8192);
    FILE *f = fopen(argv[argc - 1], "r");
    setvbuf(f, NULL, _IONBF, 0);
    if (!fread(config, 1, 8191, f)) return 1;
    fclose(f);
    uint64_t token, server, listener, client, conn, there;
    need(tc_token_new(20000000000LL, &token, &e), "token", e);
    need(tc_server_new(config, &server, &e), "server", e);
    wiped(config);
    need(tc_server_start(server, token, &e), "start", e);
    need(tc_server_listen(server, token, 47823, TC_TCP, &listener, &e), "listen", e);
    need(tc_info(server, token, &info, &e), "info", e);
    char *a = strstr(info, "\"address\":\"") + 11, *json = calloc(1, 8192);
    snprintf(json, 8192, "{\"address\":\"%.*s\"}", (int)strcspn(a, "\""), a);
    tc_free(info);
    need(tc_client_new(json, &client, &e), "client", e);
    wiped(json);
    need(tc_client_dial(client, token, 47823, TC_TCP, &conn, &e), "dial", e);
    need(tc_listener_accept(listener, token, &there, &e), "accept", e);
    need(tc_close(conn, &e), "close", e);
    need(tc_close(client, &e), "close", e);
    need(tc_close(server, &e), "close", e);
    puts("done");
    return 0;
}

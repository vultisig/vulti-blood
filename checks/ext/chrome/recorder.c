/* Between Chromium and the real vulti-native-host, in run.py's runs alone: hands each message to the script before the helper has it, and each reply before the
   browser has it. Not a byte is changed. In C, since a browser starts one for each message and waits for it.      recorder SOCKET HELPER */
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/un.h>
#include <unistd.h>

static int all(int fd, char *b, size_t n, int out) {
    while (n > 0) { ssize_t k = out ? write(fd, b, n) : read(fd, b, n); if (k <= 0) return 0; b += k; n -= (size_t)k; }
    return 1;
}
/* A frame with its length, after one byte of room for the script's mark. */
static char *frame(int fd, uint32_t *n) {
    if (!all(fd, (char *)n, 4, 0) || *n > (64u << 20)) return NULL;
    char *b = malloc((size_t)*n + 5); if (b == NULL) return NULL;
    memcpy(b + 1, n, 4);
    if (!all(fd, b + 5, *n, 0)) { free(b); return NULL; }
    return b;
}
static int tell(int s, char mark, char *b, uint32_t n) { char ok; b[0] = mark; return all(s, b, (size_t)n + 5, 1) && all(s, &ok, 1, 0); }

int main(int c, char **v) {
    int in[2], back[2]; struct sockaddr_un a = { .sun_family = AF_UNIX };
    if (c < 3 || strlen(v[1]) >= sizeof a.sun_path || pipe(in) || pipe(back)) return 2;
    strcpy(a.sun_path, v[1]);
    int s = socket(AF_UNIX, SOCK_STREAM, 0);
    if (connect(s, (struct sockaddr *)&a, sizeof a)) return 3;
    pid_t p = fork();
    if (p < 0) return 5;
    /* The process that the browser started becomes the helper, and this work is done in the other: the app looks at who started the helper. */
    if (p > 0) { dup2(in[0], 0); dup2(back[1], 1); close(in[0]); close(in[1]); close(back[0]); close(back[1]); close(s); execv(v[2], v + 2); _exit(4); }
    close(in[0]); close(back[1]);
    for (uint32_t n;;) {
        char *b = frame(0, &n);
        if (b == NULL || !tell(s, 'A', b, n) || !all(in[1], b + 1, (size_t)n + 4, 1)) break;
        free(b);
        if ((b = frame(back[0], &n)) == NULL || !tell(s, 'R', b, n) || !all(1, b + 1, (size_t)n + 4, 1)) break;
        free(b);
    }
    return 0;
}

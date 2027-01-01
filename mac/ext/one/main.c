/* The app's program where the app is a library (one.blood). A library does not see its program's arguments, so in a test build they go to it in VULTI_ARGS, parted by tabs
   (build.sh): without them "window FOLDER" would open the owner's real folder and keys. If they cannot be handed over, nothing is started.
   A release build takes no words, and has no variable for them. */
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
int32_t vulti_app_main(void);
#ifdef VB_RELEASE
int main(int n, char **a) {
    (void)a;
    if (n > 1) { fputs("It starts in its bundle, with nothing said to it\n", stderr); return 2; }
    return vulti_app_main();
}
#else
int main(int n, char **a) {
    if (n > 1) {
        size_t room = 0;
        for (int i = 1; i < n; i++) room += strlen(a[i]) + 1;
        char *all = calloc(room, 1);
        for (int i = 1; all && i < n; i++) {
            if (!*a[i] || strchr(a[i], '\t')) { free(all); all = NULL; break; }
            if (i > 1) strcat(all, "\t");
            strcat(all, a[i]);
        }
        if (!all || setenv("VULTI_ARGS", all, 1)) { fputs("vulti: an argument that is empty or has a tab in it\n", stderr); return 64; }
        free(all);
    }
    return vulti_app_main();
}
#endif

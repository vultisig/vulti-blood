/* What cross.c asks of a folder's list, for Windows: names in their order. */
#include <windows.h>
#include <io.h>
#include <stdlib.h>
#include <string.h>
struct dirent { char d_name[260]; };
static int alphasort(const struct dirent **a, const struct dirent **b) { return strcmp((*a)->d_name, (*b)->d_name); }
static int scandir(const char *dir, struct dirent ***all, void *none, int (*by)(const struct dirent **, const struct dirent **)) {
    char p[1024]; WIN32_FIND_DATAA f; (void)none; strcpy(p, dir); strcat(p, "/*"); HANDLE h = FindFirstFileA(p, &f); int n = 0; *all = NULL; if (h == INVALID_HANDLE_VALUE) return -1;
    do { *all = realloc(*all, (size_t)(n + 1) * sizeof **all); (*all)[n] = malloc(sizeof(struct dirent)); strcpy((*all)[n++]->d_name, f.cFileName); } while (FindNextFileA(h, &f));
    FindClose(h); qsort(*all, (size_t)n, sizeof **all, (int (*)(const void *, const void *))by); return n;
}

#pragma once
#include <stddef.h>
void *malloc(size_t); void free(void *);
char *getenv(const char *name);
int setenv(const char *name, const char *value, int overwrite);

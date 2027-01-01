// In a release build alone, of the app and of its helpers, on every system: before Blood's runtime or the toolkit looks, the switches they would take from the
// environment are gone. Some write out where the program allocates, or addresses, or when it draws; one takes a copied password to another pasteboard
// (reports/secure/environment.md). Until the runtime and the toolkit are built without them; then this goes too.
// By the beginnings of their names, so that one that a later Blood brings is gone as well. Four are the toolkit's own way of working and stay.
// workspace.sh and helpers.sh put it in; release/switches.py runs what was built. It may stand behind other C in one file.
#include <stdlib.h>
#include <string.h>

static int is_a_switch(const char *n) {
    static const char *const stay[] = {"CLIP_GUARD", "FORCE_WARP", "PREFER_WARP", "CLEARTYPE"};
    if (!strncmp(n, "BLOOD_RT_", 9) || !strncmp(n, "BLOOD_PROFILE_", 14)) return 1;
    if (strncmp(n, "BLOOD_UI_", 9)) return 0;
    for (unsigned i = 0; i < sizeof stay / sizeof *stay; i++) {
        size_t k = strlen(stay[i]);
        if (!strncmp(n + 9, stay[i], k) && (n[9 + k] == '=' || !n[9 + k])) return 0;
    }
    return 1;
}

#ifdef _WIN32
#include <windows.h>
// The system's list and the C library's two; a name is the same there in small letters.
__attribute__((constructor(101))) static void no_switches(void) {
    wchar_t *all = GetEnvironmentStringsW();
    if (!all) return;
    for (const wchar_t *at = all; *at; at += wcslen(at) + 1) {
        wchar_t name[128]; char plain[128]; unsigned k = 0;
        for (; k < 127 && at[k] && at[k] != L'='; k++) {
            name[k] = at[k];
            plain[k] = at[k] >= L'a' && at[k] <= L'z' ? (char)(at[k] - 32) : at[k] < 128 ? (char)at[k] : '?';
        }
        name[k] = 0; plain[k] = 0;
        if (at[k] == L'=' && is_a_switch(plain)) { _wputenv_s(name, L""); SetEnvironmentVariableW(name, NULL); }
    }
    FreeEnvironmentStringsW(all);
}
#else
// A Mac's app is a library (mac/ext/one), and Apple gives a library this way to it and no other (environ(7)).
#ifdef __ENVIRONMENT_MAC_OS_X_VERSION_MIN_REQUIRED__
extern char ***_NSGetEnviron(void);
#define environ (*_NSGetEnviron())
#else
extern char **environ;
#endif
// Apple's linker takes no number: there it is enough to be before `main`, where the runtime first looks.
#ifdef __APPLE__
__attribute__((constructor))
#else
__attribute__((constructor(101)))
#endif
static void no_switches(void) {
    if (!environ) return;
    char **to = environ;
    for (char **at = environ; *at; at++) if (!is_a_switch(*at)) *to++ = *at;
    *to = NULL;
}
#endif

// opens.dylib: inside a program of mine only: writes to the file OPENS which paths it opens, makes, renames or removes, and how often it asks the keychain. FAILSET: setenv of VULTI_ARGS fails.
#include <CoreFoundation/CoreFoundation.h>
#include <Security/Security.h>
#include <errno.h>
#include <fcntl.h>
#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>
static int fd = -1, failset;
__attribute__((constructor)) static void go(void) { const char *p = getenv("OPENS"); failset = getenv("FAILSET") != 0; if (p) fd = open(p, O_WRONLY | O_CREAT | O_APPEND, 0600); unsetenv("OPENS"); }
static void say(const char *what, const char *p) { if (fd < 0 || !p) return; if (!strstr(p, "Application Support") && !strstr(p, "Group Containers") && !strstr(p, "/e107/r-") && !strstr(p, "/Users/Shared") && !strstr(p, "Preferences") && strcmp(what, "keychain")) return; char b[1400]; int n = snprintf(b, sizeof b, "%s %s\n", what, p); write(fd, b, (size_t)n); }
static int o_open(const char *p, int f, ...) { va_list a; va_start(a, f); int m = f & O_CREAT ? va_arg(a, int) : 0; va_end(a); say(f & (O_WRONLY | O_RDWR | O_CREAT) ? "write" : "read", p); return open(p, f, m); }
static int o_openat(int d, const char *p, int f, ...) { va_list a; va_start(a, f); int m = f & O_CREAT ? va_arg(a, int) : 0; va_end(a); say(f & (O_WRONLY | O_RDWR | O_CREAT) ? "write" : "read", p); return openat(d, p, f, m); }
static int o_rename(const char *a, const char *b) { say("rename", b); return rename(a, b); }
static int o_renameat(int x, const char *a, int y, const char *b) { say("rename", b); return renameat(x, a, y, b); }
static int o_renamex(int x, const char *a, int y, const char *b, unsigned f) { say("rename", b); return renameatx_np(x, a, y, b, f); }
static int o_mkdir(const char *p, mode_t m) { say("mkdir", p); return mkdir(p, m); }
static int o_mkdirat(int d, const char *p, mode_t m) { say("mkdir", p); return mkdirat(d, p, m); }
static int o_unlink(const char *p) { say("unlink", p); return unlink(p); }
static int o_unlinkat(int d, const char *p, int f) { say("unlink", p); return unlinkat(d, p, f); }
static int o_setenv(const char *n, const char *v, int o) { if (failset && !strcmp(n, "VULTI_ARGS")) { errno = ENOMEM; return -1; } return setenv(n, v, o); }
static void key(const char *w, CFDictionaryRef q) { char s[300] = "?", t[340]; CFTypeRef v = q ? CFDictionaryGetValue(q, kSecAttrService) : 0; if (v && CFGetTypeID(v) == CFStringGetTypeID()) CFStringGetCString(v, s, sizeof s, kCFStringEncodingUTF8); snprintf(t, sizeof t, "%s service %s", w, s); say("keychain", t); }
static OSStatus o_copy(CFDictionaryRef q, CFTypeRef *r) { key("look", q); return SecItemCopyMatching(q, r); }
static OSStatus o_add(CFDictionaryRef q, CFTypeRef *r) { key("add", q); return SecItemAdd(q, r); }
static OSStatus o_upd(CFDictionaryRef q, CFDictionaryRef c) { key("update", q); return SecItemUpdate(q, c); }
static OSStatus o_del(CFDictionaryRef q) { key("delete", q); return SecItemDelete(q); }
#define S(a, b) __attribute__((used)) static struct { const void *n, *o; } i_##a __attribute__((section("__DATA,__interpose"))) = { (const void *)a, (const void *)b }
S(o_open, open); S(o_openat, openat); S(o_rename, rename); S(o_renameat, renameat); S(o_renamex, renameatx_np); S(o_mkdir, mkdir); S(o_mkdirat, mkdirat); S(o_unlink, unlink); S(o_unlinkat, unlinkat); S(o_setenv, setenv);
S(o_copy, SecItemCopyMatching); S(o_add, SecItemAdd); S(o_upd, SecItemUpdate); S(o_del, SecItemDelete);

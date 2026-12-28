/* A native bridge for dalvikvm64 on Google's x86-64 images: libndk_translation, told that the program is for arm64. Android tells it so when it
 * starts an app; `dalvikvm64 -Xforce-nb-testing` names the machine's own processor instead. TESTS ONLY. */
#include <dlfcn.h>
#include <stdbool.h>
#include <stdint.h>
#include <string.h>
typedef struct { uint32_t version; bool (*initialize)(const void *, const char *, const char *); void *rest[24]; } Bridge;
__attribute__((visibility("default"))) Bridge NativeBridgeItf;
static bool (*theirs)(const void *, const char *, const char *);
static bool as_arm64(const void *runtime, const char *folder, const char *isa) { (void)isa; return theirs(runtime, folder, "arm64"); }
static const void *(*env)(const char *);
static const void *arm64s(const char *isa) { (void)isa; return env("arm64"); }
__attribute__((constructor)) static void take(void) {
    void *l = dlopen("libndk_translation.so", RTLD_NOW); const Bridge *b = l ? dlsym(l, "NativeBridgeItf") : 0;
    if (!b) return;
    NativeBridgeItf.version = b->version; theirs = b->initialize; NativeBridgeItf.initialize = as_arm64;
    memcpy(NativeBridgeItf.rest, b->rest, (b->version >= 7 ? 18 : b->version >= 6 ? 16 : 14) * sizeof(void *));
    env = (const void *(*)(const char *))b->rest[3]; NativeBridgeItf.rest[3] = (void *)arm64s;    /* getAppEnv */
}

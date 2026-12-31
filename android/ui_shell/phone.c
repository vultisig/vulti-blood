// From Blood to Phone.java, on any thread. The answer is kept here for the thread that asked until it takes it, and every copy of what was
// asked and answered is wiped: the arrays of Java's that carried it, and the one here.
#include <android/log.h>
#include <ifaddrs.h>
#include <jni.h>
#include <net/if.h>
#include <netinet/in.h>
#include <pthread.h>
#include <signal.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <sys/prctl.h>
#include <time.h>
#include <unistd.h>

#define HIDDEN __attribute__((visibility("hidden")))

static JavaVM *vm;
static jclass phone;
static jmethodID ask;
static pthread_key_t here;
static _Thread_local uint8_t *kept;
static _Thread_local uint64_t kept_len;

static void wipe(void *p, uint64_t n) { volatile uint8_t *b = p; while (n--) *b++ = 0; }
static void gone(void *unused) { (void)unused; (*vm)->DetachCurrentThread(vm); }

static JNIEnv *env_of(void) {
    JNIEnv *env = NULL;
    if (!vm) return NULL;
    if ((*vm)->GetEnv(vm, (void **)&env, JNI_VERSION_1_6) == JNI_OK) return env;
    if ((*vm)->AttachCurrentThread(vm, &env, NULL) != JNI_OK) return NULL;
    pthread_setspecific(here, env);     // it is let go when the thread ends
    return env;
}

// From Phone.java to Blood (sheet_host.blood), on a thread that is not the main one. The copy of `a` here is wiped.
extern int32_t blood_last_trap_code(void);
extern uint64_t vulti_phone_call(uint32_t what, uint64_t n, const uint8_t *a, uint64_t an);
static jlong blood(JNIEnv *env, jclass unused, jint what, jlong n, jbyteArray a) {
    (void)unused;
    jsize len = a ? (*env)->GetArrayLength(env, a) : 0;
    uint8_t *b = malloc(len ? (size_t)len : 1);
    if (!b) return 0;
    if (len) (*env)->GetByteArrayRegion(env, a, 0, len, (jbyte *)b);
    uint64_t r = vulti_phone_call((uint32_t)what, (uint64_t)n, b, (uint64_t)len);
    wipe(b, (uint64_t)len);
    free(b);
    // A trap ends the call and not the app: 0 is its answer. Its kind alone goes to the log (decision 63): its text has values in it, such as an index
    // that was made from a secret.
    int32_t kind = blood_last_trap_code();
    if (kind) __android_log_print(ANDROID_LOG_ERROR, "Vulti", "trap %d", (int)kind);
    return (jlong)r;
}

// Nothing of a vault is left behind by a crash (decision 63): the process ends at once, before Android writes its registers and the memory
// near them into a report, and nobody may read its memory. What ART does with the same signals, it still does first.
static void ended(int n) { _exit(128 + n); }
static void JNICALL quiet(JNIEnv *env, jclass c) {
    (void)env; (void)c;
    (void)prctl(PR_SET_DUMPABLE, 0, 0, 0, 0);
    struct sigaction a = {.sa_handler = ended, .sa_flags = SA_ONSTACK};
    const int all[] = {SIGSEGV, SIGBUS, SIGILL, SIGFPE, SIGTRAP, SIGABRT, SIGSYS};
    for (size_t i = 0; i < sizeof all / sizeof *all; i++) (void)sigaction(all[i], &a, NULL);
}

// In JNI_OnLoad, where the app's own classes are found.
HIDDEN int32_t vulti_phone_load(uint64_t java) {
    vm = (JavaVM *)(uintptr_t)java;
    JNIEnv *env = NULL;
    if ((*vm)->GetEnv(vm, (void **)&env, JNI_VERSION_1_6) != JNI_OK || pthread_key_create(&here, gone)) return -1;
    jclass c = (*env)->FindClass(env, "com/vulti/blood/Phone");
    if (!c) { (*env)->ExceptionClear(env); return -1; }
    ask = (*env)->GetStaticMethodID(env, c, "ask", "(I[B[B)[B");
    if (!ask) { (*env)->ExceptionClear(env); return -1; }
    phone = (*env)->NewGlobalRef(env, c);
    const JNINativeMethod calls[] = {{"blood", "(IJ[B)J", (void *)blood}, {"quiet", "()V", (void *)quiet}};
    return (*env)->RegisterNatives(env, c, calls, 2) == JNI_OK ? 0 : -1;
}

static void wipe_java(JNIEnv *env, jbyteArray a, jsize n) {
    static const jbyte zeros[4096];
    for (jsize at = 0; at < n; at += 4096) (*env)->SetByteArrayRegion(env, a, at, n - at < 4096 ? n - at : 4096, zeros);
}
static void drop(void) { if (kept) { wipe(kept, kept_len); free(kept); } kept = NULL; kept_len = 0; }

// The answer's length, or -1 for none.
HIDDEN int64_t vulti_phone_ask(int32_t what, const uint8_t *a, uint64_t an, const uint8_t *b, uint64_t bn) {
    drop();
    JNIEnv *env = phone ? env_of() : NULL;
    if (!env || an > INT32_MAX || bn > INT32_MAX || (*env)->PushLocalFrame(env, 4) != JNI_OK) return -1;
    int64_t out = -1;
    jbyteArray ja = (*env)->NewByteArray(env, (jsize)an), jb = ja ? (*env)->NewByteArray(env, (jsize)bn) : NULL;
    if (ja && jb) {
        if (an) (*env)->SetByteArrayRegion(env, ja, 0, (jsize)an, (const jbyte *)a);
        if (bn) (*env)->SetByteArrayRegion(env, jb, 0, (jsize)bn, (const jbyte *)b);
        jbyteArray r = (*env)->CallStaticObjectMethod(env, phone, ask, (jint)what, ja, jb);
        if ((*env)->ExceptionCheck(env)) { (*env)->ExceptionClear(env); r = NULL; }
        wipe_java(env, ja, (jsize)an);
        wipe_java(env, jb, (jsize)bn);
        if (r) {
            jsize n = (*env)->GetArrayLength(env, r);
            kept = malloc(n ? (size_t)n : 1);
            if (kept) { (*env)->GetByteArrayRegion(env, r, 0, n, (jbyte *)kept); kept_len = (uint64_t)n; out = n; }
            wipe_java(env, r, n);
        }
    }
    if ((*env)->ExceptionCheck(env)) (*env)->ExceptionClear(env);
    (*env)->PopLocalFrame(env, NULL);
    return out;
}

// Into `out`, which has room for all of it; and it is wiped here.
HIDDEN void vulti_phone_take(uint8_t *out, uint64_t n) {
    if (kept && n >= kept_len && kept_len) memcpy(out, kept, kept_len);
    drop();
}

// An address, or a mask of the same family; IPv4 in IPv6. 0: it is of another kind.
static int end_of(const struct sockaddr *a, sa_family_t family, uint8_t *to) {
    memset(to, 0, 10);
    to[10] = to[11] = 0xff;
    if (family == AF_INET) memcpy(to + 12, &((const struct sockaddr_in *)a)->sin_addr, 4);
    else if (family == AF_INET6) memcpy(to, &((const struct sockaddr_in6 *)a)->sin6_addr, 16);
    else return 0;
    return 1;
}
// The phone's own addresses, for the other device to try: /proc/net is closed to an app, and Android's getifaddrs is not. For each: 1 if its interface is
// up, 1 if it is the loopback, the address, its mask, the name's length and the name (libtailcat.listed_ends). What finds no room is left out.
HIDDEN uint64_t vulti_phone_ends(uint8_t *out, uint64_t n) {
    struct ifaddrs *all = NULL;
    uint64_t at = 0;
    if (getifaddrs(&all)) return 0;
    for (const struct ifaddrs *i = all; i; i = i->ifa_next) {
        size_t name = i->ifa_name ? strnlen(i->ifa_name, IF_NAMESIZE) : 0;
        if (!i->ifa_addr || n - at < 35 + name || !end_of(i->ifa_addr, i->ifa_addr->sa_family, out + at + 2)) continue;
        if (!i->ifa_netmask || !end_of(i->ifa_netmask, i->ifa_addr->sa_family, out + at + 18)) memset(out + at + 18, 0xff, 16);
        out[at] = (i->ifa_flags & IFF_UP) != 0;
        out[at + 1] = (i->ifa_flags & IFF_LOOPBACK) != 0;
        out[at + 34] = (uint8_t)name;
        if (name) memcpy(out + at + 35, i->ifa_name, name);
        at += 35 + name;
    }
    freeifaddrs(all);
    return at;
}

// Nanoseconds since the phone started, sleep counted.
HIDDEN uint64_t vulti_phone_boot(void) {
    struct timespec t;
    return clock_gettime(CLOCK_BOOTTIME, &t) ? 0 : (uint64_t)t.tv_sec * 1000000000u + (uint64_t)t.tv_nsec;
}

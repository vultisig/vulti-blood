// From Blood to Phone.java, on any thread. The answer is kept here for the thread that asked until it takes it, and every copy of what was
// asked and answered is wiped: the arrays of Java's that carried it, and the one here.
#include <jni.h>
#include <pthread.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

#define HIDDEN __attribute__((visibility("hidden")))

static JavaVM *vm;
static jclass phone;
static jmethodID ask;
static pthread_key_t here;
static _Thread_local uint8_t *kept;
static _Thread_local uint64_t kept_len;

static void gone(void *unused) { (void)unused; (*vm)->DetachCurrentThread(vm); }

static JNIEnv *env_of(void) {
    JNIEnv *env = NULL;
    if (!vm) return NULL;
    if ((*vm)->GetEnv(vm, (void **)&env, JNI_VERSION_1_6) == JNI_OK) return env;
    if ((*vm)->AttachCurrentThread(vm, &env, NULL) != JNI_OK) return NULL;
    pthread_setspecific(here, env);     // it is let go when the thread ends
    return env;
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
    return 0;
}

static void wipe(void *p, uint64_t n) { volatile uint8_t *b = p; while (n--) *b++ = 0; }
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

// Nanoseconds since the phone started, sleep counted.
HIDDEN uint64_t vulti_phone_boot(void) {
    struct timespec t;
    return clock_gettime(CLOCK_BOOTTIME, &t) ? 0 : (uint64_t)t.tv_sec * 1000000000u + (uint64_t)t.tv_nsec;
}

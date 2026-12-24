/* The JNI half every generated vb_<module>_jni.c shares.
 * Written by hand; `vbgen kotlin` copies it. */
#ifndef VB_JNI_H
#define VB_JNI_H

#include <jni.h>
#include <stddef.h>
#include <stdint.h>

/* Weak: the Rust reference has none of them. */
#pragma weak blood_thread_enter
#pragma weak blood_last_trap_code
#pragma weak blood_last_trap_msg
extern int32_t blood_thread_enter(void);
extern int32_t blood_last_trap_code(void);
extern const char *blood_last_trap_msg(void);

/* One input: the memory of a direct buffer, read where it is. */
typedef struct {
    const uint8_t *ptr;
    size_t len;
} vb_in;

static void vb_throw(JNIEnv *env, const char *cls, const char *msg) {
    jclass c = (*env)->FindClass(env, cls);
    if (c != NULL) (*env)->ThrowNew(env, c, msg);
}

/* 0 with a Java exception pending when it fails. A null buffer stays a null
 * pointer whatever its length: what that means is the callee's to say. */
static int vb_in_get(JNIEnv *env, vb_in *in, jobject b, jlong len) {
    in->ptr = NULL;
    in->len = (size_t)len;
    if (b == NULL) return 1;
    in->ptr = (*env)->GetDirectBufferAddress(env, b);
    if (in->ptr == NULL || len < 0 || len > (*env)->GetDirectBufferCapacity(env, b)) {
        vb_throw(env, "java/lang/IllegalArgumentException", "not a direct buffer of that length");
        return 0;
    }
    return 1;
}

static uint8_t *vb_out(JNIEnv *env, jobject out, jlong cap) {
    uint8_t *p = (*env)->GetDirectBufferAddress(env, out);
    if (p == NULL || cap < 0 || cap > (*env)->GetDirectBufferCapacity(env, out)) {
        vb_throw(env, "java/lang/IllegalArgumentException", "not a direct buffer of that size");
        return NULL;
    }
    return p;
}

#endif

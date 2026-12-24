/* The JNI half every generated vb_<module>_jni.c shares.
 * Written by hand; `vbgen kotlin` copies it. */
#ifndef VB_JNI_H
#define VB_JNI_H

#include <jni.h>
#include <stddef.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

/* Weak: the Rust reference has none of them. */
#pragma weak blood_thread_enter
#pragma weak blood_last_trap_code
#pragma weak blood_last_trap_msg
extern int32_t blood_thread_enter(void);
extern int32_t blood_last_trap_code(void);
extern const char *blood_last_trap_msg(void);

#define VB_IN_STACK 1024

/* A copy of one input array, wiped when it goes. */
typedef struct {
    uint8_t *ptr;
    size_t len;
    uint8_t stack[VB_IN_STACK];
} vb_in;

static void vb_throw(JNIEnv *env, const char *cls, const char *msg) {
    jclass c = (*env)->FindClass(env, cls);
    if (c != NULL) (*env)->ThrowNew(env, c, msg);
}

/* 0 with a Java exception pending when it fails. A null array stays a null
 * pointer whatever its length: what that means is the callee's to say. */
static int vb_in_get(JNIEnv *env, vb_in *in, jbyteArray a, jlong len) {
    in->ptr = NULL;
    in->len = (size_t)len;
    if (a == NULL) return 1;
    if (len < 0 || len > (*env)->GetArrayLength(env, a)) {
        vb_throw(env, "java/lang/IllegalArgumentException", "length past the array");
        return 0;
    }
    in->ptr = len <= VB_IN_STACK ? in->stack : malloc((size_t)len);
    if (in->ptr == NULL) {
        vb_throw(env, "java/lang/OutOfMemoryError", "seam input");
        return 0;
    }
    (*env)->GetByteArrayRegion(env, a, 0, (jsize)len, (jbyte *)in->ptr);
    return 1;
}

static void vb_in_free(vb_in *in) {
    if (in->ptr == NULL) return;
    volatile uint8_t *p = in->ptr;
    for (size_t i = 0; i < in->len; i++) p[i] = 0;
    if (in->ptr != in->stack) free(in->ptr);
    in->ptr = NULL;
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

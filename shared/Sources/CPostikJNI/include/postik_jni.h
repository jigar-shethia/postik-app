#ifndef POSTIK_JNI_H
#define POSTIK_JNI_H

#ifdef __ANDROID__
#include <jni.h>
#include <stdbool.h>
#include <stdlib.h>

static inline jstring postik_jni_new_string_utf(JNIEnv *env, const char *utf) {
    return (*env)->NewStringUTF(env, utf);
}

static inline const char *postik_jni_get_string_utf(JNIEnv *env, jstring str) {
    if (!str) return NULL;
    return (*env)->GetStringUTFChars(env, str, NULL);
}

static inline void postik_jni_release_string_utf(JNIEnv *env, jstring str, const char *chars) {
    if (str && chars) {
        (*env)->ReleaseStringUTFChars(env, str, chars);
    }
}

void postik_jni_register_callback(JNIEnv *env, jobject callback);
void postik_jni_storage_save_tokens(const char *access_token, const char *refresh_token);
char *postik_jni_storage_get_access_token(void);
char *postik_jni_storage_get_refresh_token(void);
void postik_jni_storage_save_registration_token(const char *token);
char *postik_jni_storage_get_registration_token(void);
void postik_jni_storage_clear_all(void);
void postik_jni_notify_session_expired(void);
void postik_jni_free_cstr(char *ptr);
#endif

#endif

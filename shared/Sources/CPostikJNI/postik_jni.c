#include "postik_jni.h"

#ifdef __ANDROID__
#include <pthread.h>
#include <string.h>

static pthread_mutex_t g_bridge_mutex = PTHREAD_MUTEX_INITIALIZER;
static JavaVM *g_jvm = NULL;
static jobject g_callback = NULL;

static jmethodID g_mid_save_tokens = NULL;
static jmethodID g_mid_get_access_token = NULL;
static jmethodID g_mid_get_refresh_token = NULL;
static jmethodID g_mid_save_reg_token = NULL;
static jmethodID g_mid_get_reg_token = NULL;
static jmethodID g_mid_clear_all = NULL;
static jmethodID g_mid_session_expired = NULL;

static JNIEnv *acquire_jni_env(bool *did_attach) {
    *did_attach = false;
    if (!g_jvm) return NULL;

    JNIEnv *env = NULL;
    jint status = (*g_jvm)->GetEnv(g_jvm, (void **)&env, JNI_VERSION_1_6);
    if (status == JNI_OK) {
        return env;
    }
    if (status == JNI_EDETACHED) {
        if ((*g_jvm)->AttachCurrentThread(g_jvm, &env, NULL) == JNI_OK) {
            *did_attach = true;
            return env;
        }
    }
    return NULL;
}

static void release_jni_env(bool did_attach) {
    if (did_attach && g_jvm) {
        (*g_jvm)->DetachCurrentThread(g_jvm);
    }
}

void postik_jni_register_callback(JNIEnv *env, jobject callback) {
    pthread_mutex_lock(&g_bridge_mutex);
    if (!g_jvm) {
        (*env)->GetJavaVM(env, &g_jvm);
    }
    if (g_callback) {
        (*env)->DeleteGlobalRef(env, g_callback);
        g_callback = NULL;
    }
    if (callback) {
        g_callback = (*env)->NewGlobalRef(env, callback);
        jclass cls = (*env)->GetObjectClass(env, callback);
        if (cls) {
            g_mid_save_tokens = (*env)->GetMethodID(env, cls, "saveTokens", "(Ljava/lang/String;Ljava/lang/String;)V");
            g_mid_get_access_token = (*env)->GetMethodID(env, cls, "getAccessToken", "()Ljava/lang/String;");
            g_mid_get_refresh_token = (*env)->GetMethodID(env, cls, "getRefreshToken", "()Ljava/lang/String;");
            g_mid_save_reg_token = (*env)->GetMethodID(env, cls, "saveRegistrationToken", "(Ljava/lang/String;)V");
            g_mid_get_reg_token = (*env)->GetMethodID(env, cls, "getRegistrationToken", "()Ljava/lang/String;");
            g_mid_clear_all = (*env)->GetMethodID(env, cls, "clearAllTokens", "()V");
            g_mid_session_expired = (*env)->GetMethodID(env, cls, "onSessionExpired", "()V");
            (*env)->DeleteLocalRef(env, cls);
        }
    }
    pthread_mutex_unlock(&g_bridge_mutex);
}

void postik_jni_storage_save_tokens(const char *access_token, const char *refresh_token) {
    bool did_attach = false;
    JNIEnv *env = acquire_jni_env(&did_attach);
    if (!env || !g_callback || !g_mid_save_tokens) {
        release_jni_env(did_attach);
        return;
    }
    jstring j_access = (*env)->NewStringUTF(env, access_token ? access_token : "");
    jstring j_refresh = (*env)->NewStringUTF(env, refresh_token ? refresh_token : "");
    (*env)->CallVoidMethod(env, g_callback, g_mid_save_tokens, j_access, j_refresh);
    if (j_access) (*env)->DeleteLocalRef(env, j_access);
    if (j_refresh) (*env)->DeleteLocalRef(env, j_refresh);
    release_jni_env(did_attach);
}

static char *call_string_getter(jmethodID mid) {
    bool did_attach = false;
    JNIEnv *env = acquire_jni_env(&did_attach);
    if (!env || !g_callback || !mid) {
        release_jni_env(did_attach);
        return NULL;
    }
    jstring j_val = (jstring)(*env)->CallObjectMethod(env, g_callback, mid);
    if (!j_val) {
        release_jni_env(did_attach);
        return NULL;
    }
    const char *utf = (*env)->GetStringUTFChars(env, j_val, NULL);
    char *copy = utf ? strdup(utf) : NULL;
    if (utf) {
        (*env)->ReleaseStringUTFChars(env, j_val, utf);
    }
    (*env)->DeleteLocalRef(env, j_val);
    release_jni_env(did_attach);
    return copy;
}

char *postik_jni_storage_get_access_token(void) {
    return call_string_getter(g_mid_get_access_token);
}

char *postik_jni_storage_get_refresh_token(void) {
    return call_string_getter(g_mid_get_refresh_token);
}

void postik_jni_storage_save_registration_token(const char *token) {
    bool did_attach = false;
    JNIEnv *env = acquire_jni_env(&did_attach);
    if (!env || !g_callback || !g_mid_save_reg_token) {
        release_jni_env(did_attach);
        return;
    }
    jstring j_token = (*env)->NewStringUTF(env, token ? token : "");
    (*env)->CallVoidMethod(env, g_callback, g_mid_save_reg_token, j_token);
    if (j_token) (*env)->DeleteLocalRef(env, j_token);
    release_jni_env(did_attach);
}

char *postik_jni_storage_get_registration_token(void) {
    return call_string_getter(g_mid_get_reg_token);
}

void postik_jni_storage_clear_all(void) {
    bool did_attach = false;
    JNIEnv *env = acquire_jni_env(&did_attach);
    if (env && g_callback && g_mid_clear_all) {
        (*env)->CallVoidMethod(env, g_callback, g_mid_clear_all);
    }
    release_jni_env(did_attach);
}

void postik_jni_notify_session_expired(void) {
    bool did_attach = false;
    JNIEnv *env = acquire_jni_env(&did_attach);
    if (env && g_callback && g_mid_session_expired) {
        (*env)->CallVoidMethod(env, g_callback, g_mid_session_expired);
    }
    release_jni_env(did_attach);
}

void postik_jni_free_cstr(char *ptr) {
    if (ptr) free(ptr);
}
#endif

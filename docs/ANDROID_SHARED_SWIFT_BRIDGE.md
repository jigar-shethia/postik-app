# How Android Uses the Shared Swift Core (Step-by-Step)

Because Android apps run **Kotlin** on the JVM/ART runtime while Postik's shared business logic, networking, and design tokens live in **Swift**, Android cannot import Swift modules directly the way iOS (`iosApp`) does. Instead, the shared Swift code is compiled into a native library (`.so`) and called from Kotlin over **JNI (Java Native Interface)** using JSON messages.

> Animated walkthrough video: [android-swift-bridge-explainer.mp4](android-swift-bridge-explainer.mp4)

```text
Compose UI (AuthScreens.kt / PostikTheme.kt)
    │ calls Kotlin suspend functions on Dispatchers.IO
    ▼
PostikSwiftBridge.kt ──(JSON over JNI)──▶ PostikJNI.swift (libPostikAndroidJNI.so)
    ▲                                              │
    │ (Callbacks via CPostikJNI / postik_jni.c)    ▼
AndroidSecureTokenStorage.kt ◀───────────── PostikContainer (Shared Logic & Networking)
```

---

## Step 1: Compiling Swift into Android `.so` Libraries

Before Android packages an APK, Gradle executes `buildSwiftAndroidDebug` (or `buildSwiftAndroidRelease`) configured in `androidApp/build.gradle.kts`:

- That Gradle task runs `shared/scripts/build-android.sh` whenever `shared/Sources` or `shared/Package.swift` changes.
- The script cross-compiles the `PostikAndroidJNI` target (which pulls in `PostikShared`, `PostikAuth`, `PostikNetwork`, `PostikStorage`, `PostikDesignSystem`, `PostikDomain`, and `CPostikJNI`) for the configured Android ABIs (`arm64-v8a` for physical devices and `x86_64` for emulators).
- `libPostikAndroidJNI.so` and the required Swift/NDK runtime `.so` libraries are staged into `androidApp/build/generated/jniLibs/<abi>/`, which is registered in `android.sourceSets["main"].jniLibs` so Android includes them in the final APK.

---

## Step 2: Loading the Native Library and Linking JNI Functions

In `androidApp/src/main/kotlin/com/postik/app/swiftbridge/PostikSwiftBridge.kt`:

1. `PostikSwiftBridge` loads the native library at class initialization:
   ```kotlin
   init {
       System.loadLibrary("PostikAndroidJNI")
   }
   ```
2. At the bottom of `PostikSwiftBridge`, Kotlin declares `external fun` entry points (such as `nativeInitialize`, `nativeDesignTokensJson`, `nativeLoginDispatchJson`, `nativeOtpStartJson`, etc.) with no Kotlin function body.
3. ART binds each `external fun` directly to the matching `@_cdecl("Java_com_postik_app_swiftbridge_PostikSwiftBridge_...")` function exported from `shared/Sources/PostikAndroidJNI/PostikJNI.swift`.

---

## Step 3: Sharing Colors and Design Tokens

Android does not duplicate hex color constants in Kotlin:

1. In `androidApp/src/main/kotlin/com/postik/app/ui/theme/PostikTheme.kt`, `PostikColors.palette` lazily calls `PostikSwiftBridge.designTokens()`.
2. Kotlin calls `nativeDesignTokensJson()`, which encodes `PostikDesignTokensSnapshot.current` (from `PostikDesignSystem`) into JSON.
3. Kotlin deserializes that JSON into `DesignTokensSnapshot` and maps it into `PostikPalette` and Material 3's `lightColorScheme(...)`.

---

## Step 4: App Startup and Dependency Wiring

When `MainActivity` (`androidApp/src/main/kotlin/com/postik/app/MainActivity.kt`) mounts `PostikAppRoot`:

1. `LaunchedEffect(Unit)` calls `PostikSwiftBridge.initialize(context)`.
2. Kotlin creates an `AndroidSecureTokenStorage(context)` instance (`androidApp/src/main/kotlin/com/postik/app/storage/AndroidSecureTokenStorage.kt`), which encrypts tokens using Android Keystore AES-256-GCM and stores them in `SharedPreferences`.
3. Kotlin calls `nativeInitialize(baseUrl, deviceId, storage, debugLogging)` (defaulting `baseUrl` to `http://10.0.2.2:8000/api/v1` for the Android emulator).
4. Inside `PostikJNI.swift`, `BridgeSessionRegistry.shared` builds a `PostikContainer` (the same composition root used by iOS) along with `LoginStore`, `RegisterStore`, and per-session `OtpStore` instances.

---

## Step 5: Sending UI Events from Compose to Swift (Kotlin -> Swift)

Jetpack Compose screens in `androidApp/src/main/kotlin/com/postik/app/ui/auth/AuthScreens.kt` keep validation, API calls, and token management inside Swift:

1. When the user interacts with a screen (e.g., types a phone number or taps Continue), Compose calls a suspending method on `PostikSwiftBridge` (executed on `Dispatchers.IO`).
2. `PostikSwiftBridge` wraps the event as a JSON string (e.g., `{"continueClicked":{}}`) and calls `nativeLoginDispatchJson(...)`.
3. `PostikJNI.swift` uses `runBlocking` (wrapping a `DispatchSemaphore` around a detached Swift `Task`) to execute the `async` Swift store (`LoginStore.dispatch(...)`, `OtpStore.dispatch(...)`, or `RegisterStore.dispatch(...)`) and returns a JSON `StoreTransition` containing both the updated UI `state` and one-off `effects`.
4. Kotlin parses that JSON into `LoginTransition` / `OtpTransition` / `RegisterTransition`, updates Compose state, and handles navigation effects (`NavigateToOtp`, `NavigateToRegister`, `NavigateToHome`, `NavigateBackToLogin`).

---

## Step 6: Reverse Callbacks for Secure Token Storage (Swift -> C -> Kotlin)

Because Swift on Android cannot access Android's `KeyStore` or `SharedPreferences` directly, storage calls flow back to Kotlin through C:

1. During `nativeInitialize`, `shared/Sources/CPostikJNI/postik_jni.c` (`postik_jni_register_callback`) stores a JNI `JavaVM *`, a global reference to the Kotlin `PostikStorageCallback` (`AndroidSecureTokenStorage`), and caches JNI method IDs (`saveTokens`, `getAccessToken`, `getRefreshToken`, `saveRegistrationToken`, `getRegistrationToken`, `clearAllTokens`, `onSessionExpired`).
2. Inside Swift, `AndroidTokenStorageBackend` implements `TokenStorageBackend` by calling the C helpers (`postik_jni_storage_save_tokens`, `postik_jni_storage_get_access_token`, etc.).
3. When Swift's `AuthenticatedHTTPClient` or `AuthRepositoryImpl` reads/writes tokens, C invokes those methods on `AndroidSecureTokenStorage` via JNI.
4. If a token refresh fails (`401`), Swift's `sessionExpiredStream()` triggers `postik_jni_notify_session_expired()`, which calls `onSessionExpired()` on `AndroidSecureTokenStorage`, emitting on `PostikSwiftBridge.sessionExpiredEvents` so `MainActivity` sends the user back to Login.
